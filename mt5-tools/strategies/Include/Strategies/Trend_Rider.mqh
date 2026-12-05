#include <Indicator\ATR_Indicator.mqh>
#include <Indicator\EMA_Indicator.mqh>
#include <Trading\API.mqh>
#include <Trading\Position_Manager.mqh>

class Trend_Rider {

protected:
  static bool is_crossdown(const Input_Trend_Rider &in) {
    double c1 = iClose(in.symbol, in.timeframe, 1);
    double c2 = iClose(in.symbol, in.timeframe, 2);
    double ma = EMA_Indicator::get(in.symbol, in.timeframe, 21);

    return c1 < ma && ma <= c2;
  }

  static bool is_ongoing_downward(const Input_Trend_Rider &in) {
    double c1 = iClose(in.symbol, in.timeframe, 1);
    double c2 = iClose(in.symbol, in.timeframe, 2);

    double l1 = iLow(in.symbol, in.timeframe, 1);
    double l2 = iLow(in.symbol, in.timeframe, 2);

    return l1 < in.local_low;
  }

  static bool is_trend_bear(const Input_Trend_Rider &in) {
    double e21 = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double e50 = EMA_Indicator::get(in.symbol, in.timeframe, 50);
    double e2h = EMA_Indicator::get(in.symbol, in.timeframe, 200);

    return e21 < e50 && e50 < e2h;
  }

  static bool is_candle_bear(const Input_Trend_Rider &in) {
    string s = in.symbol;
    ENUM_TIMEFRAMES t = in.timeframe;

    double h0 = iHigh(s, t, 0);

    double c1 = iClose(s, t, 1);
    double o1 = iOpen(s, t, 1);
    double h1 = iHigh(s, t, 1);
    double l1 = iLow(s, t, 1);

    double l2 = iLow(s, t, 2);

    double ar = ATR_Indicator::get(s, t, 14);

    bool is_above_atr = o1 - c1 > ar;
    bool is_bearish_body = 2 * (o1 - c1) >= h1 - l1;
    bool is_lower_low = l1 < l2;
    bool is_below_high = h0 < h1;

    return is_above_atr && is_bearish_body && is_lower_low && is_below_high;
  }

  static bool is_valid_position_count(const Input_Trend_Rider &in) {
    int c = 0;
    uint t = 0;

    for (int i = 0; i < PositionsTotal(); i++) {
      if ((t = PositionGetTicket(i)) <= 0)
        continue;

      if (in.name == PositionGetString(POSITION_COMMENT))
        c++;
    }

    return c < in.count;
  }

  static void trail_stop_downward(const Input_Trend_Rider &in) {
    Position ps[];

    API::receive(ps, in.name);

    double s = MathCeil(iHigh(in.symbol, in.timeframe, 1));

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.price_stop <= s)
        continue;

      p.price_stop = s;

      Position_Manager::update(p);
    }
  }

  static void update_local_low(Input_Trend_Rider &io) {
    io.local_low = iLow(io.symbol, io.timeframe, 1);
  }

public:
  static void print(const Input_Trend_Rider &in) {
    double e21 = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double e50 = EMA_Indicator::get(in.symbol, in.timeframe, 50);
    double e2h = EMA_Indicator::get(in.symbol, in.timeframe, 200);
    double a = ATR_Indicator::get(in.symbol, in.timeframe, in.atr_period);

    PrintFormat("%s | ATR: %.2f | E21: %.2f | E50: %.2f | E2H: %.2f", in.name,
                a, e21, e50, e2h);
  }

  static void run(Input_Trend_Rider &io) {
    if (is_ongoing_downward(io)) {
      trail_stop_downward(io);
      update_local_low(io);
    }

    if (is_candle_bear(io) && is_crossdown(io) && is_trend_bear(io) &&
        is_valid_position_count(io)) {
      sell(io);
    }
  }

  static void sell(const Input_Trend_Rider &in) {
    Order o = {};
    double s = MathCeil(iHigh(in.symbol, in.timeframe, 1));

    for (int i = 1; i <= in.count; i++) {
      double p = SymbolInfoDouble(in.symbol, SYMBOL_BID);
      double r = s - p;

      o.type = ORDER_TYPE_SELL;
      o.symbol = in.symbol;
      o.name = in.name;
      o.price_open = p;
      o.price_exit = p - r * i;
      o.price_stop = s;
      o.volume = in.volume;

      API::send_market_order(o);
    }
  }
};