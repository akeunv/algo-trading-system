#include <Indicator\ATR_Indicator.mqh>
#include <Indicator\EMA_Indicator.mqh>
#include <Indicator\RSI_Indicator.mqh>
#include <Trading\API.mqh>
#include <Trading\Position_Manager.mqh>

class Grid_RSI {
protected:
  static double get_max_price_exit(const Position &ins[]) {
    double out = 0.0;

    for (int i = 0; i < ArraySize(ins); i++) {
      Position p = ins[i];

      out = MathMax(out, p.price_exit);
    }

    return out;
  }

  static bool is_candle_buy(const Input_Grid &in) {
    double c0 = iClose(in.symbol, in.timeframe, 0);
    double l0 = iLow(in.symbol, in.timeframe, 0);

    double c1 = iClose(in.symbol, in.timeframe, 1);
    double o1 = iOpen(in.symbol, in.timeframe, 1);
    double h1 = iHigh(in.symbol, in.timeframe, 1);
    double l1 = iLow(in.symbol, in.timeframe, 1);

    return c1 > o1 ? l0 > l1 : c0 > h1;
  }

  static bool is_candle_sell(const Input_Grid &in) {
    double c0 = iClose(in.symbol, in.timeframe, 0);
    double h0 = iHigh(in.symbol, in.timeframe, 0);

    double c1 = iClose(in.symbol, in.timeframe, 1);
    double o1 = iOpen(in.symbol, in.timeframe, 1);
    double h1 = iHigh(in.symbol, in.timeframe, 1);
    double l1 = iLow(in.symbol, in.timeframe, 1);

    return c1 < o1 ? h0 < h1 : c0 < l1;
  }

  static bool is_downtrend(const Input_Grid &in) {
    double c = iClose(in.symbol, in.timeframe, 1);
    double e = EMA_Indicator::get(in.symbol, in.timeframe, 50);

    return c < e;
  }

  static bool is_rsi_safe_buy(const Input_Grid &in) {
    return RSI_Indicator::is_overbuy(in.symbol, PERIOD_H4, 14) == false &&
           RSI_Indicator::is_overbuy(in.symbol, PERIOD_H1, 14) == false &&
           RSI_Indicator::is_overbuy(in.symbol, PERIOD_M15, 14) == false;
  }

  static bool is_rsi_safe_sell(const Input_Grid &in) {
    return RSI_Indicator::is_oversell(in.symbol, PERIOD_H4, 14) == false &&
           RSI_Indicator::is_oversell(in.symbol, PERIOD_H1, 14) == false &&
           RSI_Indicator::is_oversell(in.symbol, PERIOD_M15, 14) == false;
  }

  static bool is_uptrend(const Input_Grid &in) {
    double c = iClose(in.symbol, in.timeframe, 1);
    double e = EMA_Indicator::get(in.symbol, in.timeframe, 50);

    return c > e;
  }

  static bool is_valid_buy(const Input_Grid &in) {
    return is_uptrend(in) && is_rsi_safe_buy(in) && is_candle_buy(in) &&
           is_valid_position_count(in);
  }

  static bool is_valid_order(const Order &in) {
    return API::count_order(in.name) <= 0;
  }

  static bool is_valid_position(const Order &in) {
    return API::count_position(in.name) <= 0;
  }

  static bool is_valid_price_buy(const Input_Grid &in1, const Order &in2) {
    double e = EMA_Indicator::get(in1.symbol, in1.timeframe, 50);

    return in2.price_open > e;
  }

  static bool is_valid_price_sell(const Input_Grid &in1, const Order &in2) {
    double e = EMA_Indicator::get(in1.symbol, in1.timeframe, 50);

    return in2.price_open < e;
  }

  static bool is_valid_position_count(const Input_Grid &in) {
    return API::count_position(in.prefix) < in.count;
  }

  static bool is_valid_sell(const Input_Grid &in) {
    return is_downtrend(in) && is_rsi_safe_sell(in) && is_candle_sell(in) &&
           is_valid_position_count(in);
  }

  static void buy(const Input_Grid &in) {
    Order o = {};

    double p = SymbolInfoDouble(in.symbol, SYMBOL_ASK);
    double m = MathMod(p, in.gap_o);
    datetime t = iTime(in.symbol, in.timeframe, 0);
    int e = PeriodSeconds(in.timeframe) + (int)t;

    o.type = ORDER_TYPE_BUY_LIMIT;
    o.symbol = in.symbol;
    o.expiry = (datetime)e;
    o.price_open = p - m;
    o.price_exit = o.price_open + in.gap_e;
    o.price_stop = 0.0;
    o.volume = in.volume;
    o.name = StringFormat("%s %.2f", in.prefix, o.price_open);

    handle_order_buy(in, o);
  }

  static void handle_order_buy(const Input_Grid &in1, const Order &in2) {
    if (is_valid_order(in2) == false || is_valid_position(in2) == false ||
        is_valid_price_buy(in1, in2) == false) {
      return;
    }

    if (API::count_order(in1.prefix) > 0)
      API::remove_all(in1.prefix);

    API::send_limit_order(in2);
  }

  static void handle_order_sell(const Input_Grid &in1, const Order &in2) {
    if (is_valid_order(in2) == false || is_valid_position(in2) == false ||
        is_valid_price_sell(in1, in2) == false) {
      return;
    }

    if (API::count_order(in1.prefix) > 0)
      API::remove_all(in1.prefix);

    API::send_limit_order(in2);
  }

  static void manage_pos_count_bear(const Input_Grid &in) {
    Position ps[];

    API::receive(ps, in.prefix);

    if (in.count > ArraySize(ps))
      return;

    Position m = ps[0];
    double c = iClose(in.symbol, in.timeframe, 0);

    for (int i = 1; i < ArraySize(ps); i++) {
      Position t = ps[i];
      double d1 = MathAbs(m.price_exit - c);
      double d2 = MathAbs(t.price_exit - c);

      if (d1 < d2)
        m = t;
    }

    API::close_sell(m);
  }

  static void manage_pos_count_bull(const Input_Grid &in) {
    Position ps[];

    API::receive(ps, in.prefix);

    if (in.count > ArraySize(ps))
      return;

    Position m = ps[0];
    double c = iClose(in.symbol, in.timeframe, 0);

    for (int i = 1; i < ArraySize(ps); i++) {
      Position t = ps[i];
      double d1 = MathAbs(m.price_exit - c);
      double d2 = MathAbs(t.price_exit - c);

      if (d1 < d2)
        m = t;
    }

    API::close_buy(m);
  }

  static void manage_risk_bear(const Input_Grid &in) {
    double m = iClose(in.symbol, in.timeframe, 0);
    double h = iHigh(in.symbol, in.timeframe, 1);

    bool is_bullish = m > h;

    if (is_uptrend(in) == false && is_bullish == false) {
      return;
    }

    API::close_sell_all(in.prefix);
    API::remove_all(in.prefix);
  }

  static void manage_risk_bull(const Input_Grid &in) {
    double m = iClose(in.symbol, in.timeframe, 0);
    double l = iLow(in.symbol, in.timeframe, 1);

    bool is_bearish = m < l;

    if (is_downtrend(in) == false && is_bearish == false) {
      return;
    }

    API::close_buy_all(in.prefix);
    API::remove_all(in.prefix);
  }

  static void sell(const Input_Grid &in) {
    Order o = {};

    double p = SymbolInfoDouble(in.symbol, SYMBOL_BID);
    double m = MathMod(p, in.gap_o);
    datetime t = iTime(in.symbol, in.timeframe, 0);
    int e = PeriodSeconds(in.timeframe) + (int)t;

    o.type = ORDER_TYPE_SELL_LIMIT;
    o.symbol = in.symbol;
    o.expiry = (datetime)e;
    o.price_open = p - m + in.gap_o;
    o.price_exit = o.price_open - in.gap_e;
    o.price_stop = 0.0;
    o.volume = in.volume;
    o.name = StringFormat("%s %.2f", in.prefix, o.price_open);

    handle_order_sell(in, o);
  }

public:
  static void run_bear(const Input_Grid &in) {
    manage_pos_count_bear(in);
    manage_risk_bear(in);
    if (is_valid_sell(in))
      sell(in);
  }

  static void run_bull(const Input_Grid &in) {
    manage_pos_count_bull(in);
    manage_risk_bull(in);

    if (is_valid_buy(in))
      buy(in);
  }
};
