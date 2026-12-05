#include <Collection\Array.mqh>
#include <Engine\Calculator.mqh>
#include <Engine\History.mqh>
#include <Engine\Position_Updater.mqh>
#include <Format\Order_Name_Format.mqh>
#include <Grid_Strategy\Grid.mqh>
#include <Model\Model.mqh>
#include <Model\Validation_Model.mqh>

class Grid_Trend : Grid {
private:
  class Grid_Position_Updater : Position_Updater {
  public:
    using Position_Updater::receive_prefixed_positions;
    using Position_Updater::sort_by_price_open_desc;

    static ENUM_RESULT optimize_profit(Position_Model &ios[],
                                       const Calculation_Model &calculation) {
      Position_Model ps[];

      double min = get_min_price_exit(ios);
      double p = min;

      if (min <= 0)
        return NA;

      for (int i = 0; i < ArraySize(ios); i++) {
        Position_Model m = ios[i];

        double d = p - m.price_open;

        if (calculation.gap_a > d && m.price_exit > 0.0) {
          m.price_exit = 0.0;
          Array::add(ps, m);
        } else if (m.price_exit != p) {
          m.price_exit = p;
          p += calculation.gap_d;
          Array::add(ps, m);
        }
      }

      if (ArraySize(ps) <= 0)
        return NA;

      Array::copy(ios, ps);
      return SUCCESS;
    }

    static ENUM_RESULT update_price_stop(Position_Model &ios[],
                                         const Requirement_Model &requirement) {
      Position_Model ps[];

      for (int i = 0; i < ArraySize(ios); i++) {
        Position_Model m = ios[i];
        double s = requirement.price_min;

        if (m.price_stop >= s)
          continue;

        m.price_stop = s;

        Array::add(ps, m);
      }

      if (ArraySize(ps) <= 0)
        return NA;

      Array::copy(ios, ps);
      return SUCCESS;
    }
  };

  // The candles are the oldest first: shift 2, shift 1 and the current bar.
  static bool is_valid_trend_candle_bull(const Candle_Model &ins[],
                                         const double a1) {
    double l0 = ins[2].o.l;
    double c1 = ins[1].o.c;
    double o1 = ins[1].o.o;
    double h1 = ins[1].o.h;
    double l1 = ins[1].o.l;
    double h2 = ins[0].o.h;

    bool is_above_atr = c1 - o1 > a1;
    bool is_bullish_body = 2 * (c1 - o1) >= h1 - l1;
    bool is_higher_high = h1 > h2;
    bool is_above_low = l0 > l1;

    return is_above_atr && is_bullish_body && is_higher_high && is_above_low;
  }

  static ENUM_RESULT indicate_trend_candle(const Calculation_Model &calculation,
                                           const API_Service_Model &api) {
    string s = calculation.symbol;
    ENUM_TIMEFRAMES t = calculation.timeframe;
    Candle_Model cs[];
    double a1 = 0.0;

    if (false == History::read(cs, api, s, t, 0, 3) ||
        false == History::read_atr(a1, api, s, t, 14))
      return UNDEFINED;

    return is_valid_trend_candle_bull(cs, a1) ? SUCCESS : FAIL;
  }

  static ENUM_RESULT indicate_trend_ma(const Calculation_Model &calculation,
                                       const API_Service_Model &api) {
    string s = calculation.symbol;
    ENUM_TIMEFRAMES t = calculation.timeframe;
    double e21 = 0.0;
    double e50 = 0.0;
    double e2h = 0.0;

    if (false == History::read_ema(e21, api, s, t, 21) ||
        false == History::read_ema(e50, api, s, t, 50) ||
        false == History::read_ema(e2h, api, s, t, 200))
      return UNDEFINED;

    return e21 > e50 && e50 > e2h ? SUCCESS : FAIL;
  }

public:
  static void configure(Model &io) {
    io.callback.is_valid = Grid_Trend::is_valid;
    io.task.indicate = Grid_Trend::indicate;
    io.task.calculate = Grid_Trend::calculate;
    io.task.produce = Grid_Trend::produce;
    io.task.update = Grid_Trend::update;
  }

  // Stores the two trend checks for the validate task.
  static ENUM_RESULT indicate(Model &io) {
    io.indication.trend_candle = indicate_trend_candle(io.calculation, io.api);
    io.indication.trend_ma = indicate_trend_ma(io.calculation, io.api);

    return io.indication.trend_candle == UNDEFINED ||
                   io.indication.trend_ma == UNDEFINED
               ? FAIL
               : SUCCESS;
  }

  static ENUM_RESULT calculate(Model &io) {
    Candle_Model cs[];

    if (false == History::read(cs, io.api, io.calculation.symbol,
                               io.calculation.timeframe, 1, 1))
      return FAIL;

    double l = cs[0].o.l;
    datetime t = cs[0].o.t;
    int e = (int)t + PeriodSeconds(io.calculation.timeframe);

    io.calculation.expiry = (datetime)e;
    io.requirement.price_min = MathFloor(l);

    return SUCCESS;
  }

  static ENUM_RESULT produce(Order_Model &outs[], const Model &in) {
    ArrayResize(outs, in.calculation.count);
    Market_Model market = in.market;
    in.api.receive_market(market);

    double pr = market.price;
    double md = MathMod(pr, in.calculation.gap_a);
    double po = pr - md;
    double pe = po + in.calculation.exit_distance;
    double ps = in.requirement.price_min;

    for (int i = 0; i < in.calculation.count; i++) {
      Order_Model m = {};

      map(m, in.calculation, in.requirement.prefix, pe, po, ps);

      outs[i] = m;

      po -= in.calculation.gap_a;
      pe -= in.calculation.gap_d;
    }

    return SUCCESS;
  }

  static ENUM_RESULT update(Model &io) {
    Position_Model ps1[];
    Position_Model ps2[];

    Grid_Position_Updater::receive_prefixed_positions(ps1, io);
    Grid_Position_Updater::sort_by_price_open_desc(ps1);
    Array::copy(ps2, ps1);

    int c1 = ArraySize(ps1);
    int c2 = io.account.position_count;
    io.account.position_count = c1;

    ENUM_RESULT r1 = c1 != c2 &&
                             Grid_Position_Updater::optimize_profit(
                                 ps1, io.calculation) == SUCCESS &&
                             API_Service_Updater::update(ps1, io.api) == SUCCESS
                         ? SUCCESS
                         : NA;

    ENUM_RESULT r2 = Grid_Position_Updater::update_price_stop(
                         ps2, io.requirement) == SUCCESS &&
                             API_Service_Updater::update(ps2, io.api) == SUCCESS
                         ? SUCCESS
                         : NA;

    return r1 == NA && r2 == NA ? NA : SUCCESS;
  }

  static bool is_valid(const Validation_Model &in) {
    return in.name == SUCCESS && in.order_existence == SUCCESS &&
           in.position_count_max == SUCCESS &&
           in.position_existence == SUCCESS &&
           in.price_open_with_min == SUCCESS &&
           in.price_open_with_market == SUCCESS && in.trend_candle == SUCCESS &&
           in.trend_ma == SUCCESS && in.volume_with_max == SUCCESS &&
           in.volume_with_min == SUCCESS;
  }
};
