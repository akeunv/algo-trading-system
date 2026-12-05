#include <Indicator\ATR_Indicator.mqh>
#include <Indicator\EMA_Indicator.mqh>
#include <Indicator\RSI_Indicator.mqh>
#include <Trading\API.mqh>
#include <Trading\Position_Manager.mqh>

class Trend_Follower {
protected:
  static int get_pos_count(const Input_Trend_Follower &in) {
    int c = 0;
    ulong t = 0;

    for (int i = 0; i < PositionsTotal(); i++) {
      if ((t = PositionGetTicket(i)) <= 0)
        continue;

      if (in.name == PositionGetString(POSITION_COMMENT))
        c++;
    }

    return c;
  }

  static bool is_candle_buy(const Input_Trend_Follower &in) {
    double c0 = iClose(in.symbol, in.ctf, 0);
    double l0 = iLow(in.symbol, in.ctf, 0);

    double c1 = iClose(in.symbol, in.ctf, 1);
    double o1 = iOpen(in.symbol, in.ctf, 1);
    double h1 = iHigh(in.symbol, in.ctf, 1);
    double l1 = iLow(in.symbol, in.ctf, 1);

    return c1 > o1 ? l0 > l1 : c0 > h1;
  }

  static bool is_candle_sell(const Input_Trend_Follower &in) {
    double c0 = iClose(in.symbol, in.ctf, 0);
    double h0 = iHigh(in.symbol, in.ctf, 0);

    double c1 = iClose(in.symbol, in.ctf, 1);
    double o1 = iOpen(in.symbol, in.ctf, 1);
    double h1 = iHigh(in.symbol, in.ctf, 1);
    double l1 = iLow(in.symbol, in.ctf, 1);

    return c1 < o1 ? h0 < h1 : c0 < l1;
  }

  static bool is_crossdown(const Input_Trend_Follower &in) {
    double c0 = iClose(in.symbol, in.timeframe, 0);
    double c1 = iClose(in.symbol, in.timeframe, 1);
    double h1 = iHigh(in.symbol, in.timeframe, 1);
    double h2 = iHigh(in.symbol, in.timeframe, 2);
    double h3 = iHigh(in.symbol, in.timeframe, 3);

    double e = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double a = ATR_Indicator::get(in.symbol, in.timeframe, in.atr_period);
    double r = a * in.atr_multiplier * 0.5;

    return e < MathMax(h1, MathMax(h2, h3)) && c1 < e && c0 > e - r;
  }

  static bool is_crossover(const Input_Trend_Follower &in) {
    double c0 = iClose(in.symbol, in.timeframe, 0);
    double c1 = iClose(in.symbol, in.timeframe, 1);
    double l1 = iLow(in.symbol, in.timeframe, 1);
    double l2 = iLow(in.symbol, in.timeframe, 2);
    double l3 = iLow(in.symbol, in.timeframe, 3);

    double e = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double a = ATR_Indicator::get(in.symbol, in.timeframe, in.atr_period);
    double r = a * in.atr_multiplier * 0.5;

    return e > MathMin(l1, MathMin(l2, l3)) && c1 > e && c0 < e + r;
  }

  static bool is_htf_trend_bear(const Input_Trend_Follower &in) {
    double e21 = EMA_Indicator::get(in.symbol, in.htf, 21);
    double e50 = EMA_Indicator::get(in.symbol, in.htf, 50);
    double e2h = EMA_Indicator::get(in.symbol, in.htf, 200);

    return e21 < e50 && e50 < e2h;
  }

  static bool is_htf_trend_bull(const Input_Trend_Follower &in) {
    double e21 = EMA_Indicator::get(in.symbol, in.htf, 21);
    double e50 = EMA_Indicator::get(in.symbol, in.htf, 50);
    double e2h = EMA_Indicator::get(in.symbol, in.htf, 200);

    return e21 > e50 && e50 > e2h;
  }

  static bool is_rsi_safe_buy(const Input_Trend_Follower &in) {
    return RSI_Indicator::is_overbuy(in.symbol, PERIOD_H4, 14) == false &&
           RSI_Indicator::is_overbuy(in.symbol, PERIOD_H1, 14) == false &&
           RSI_Indicator::is_overbuy(in.symbol, PERIOD_M15, 14) == false;
  }

  static bool is_rsi_safe_sell(const Input_Trend_Follower &in) {
    return RSI_Indicator::is_oversell(in.symbol, PERIOD_H4, 14) == false &&
           RSI_Indicator::is_oversell(in.symbol, PERIOD_H1, 14) == false &&
           RSI_Indicator::is_oversell(in.symbol, PERIOD_M15, 14) == false;
  }

  static bool is_trend_bear(const Input_Trend_Follower &in) {
    double e21 = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double e50 = EMA_Indicator::get(in.symbol, in.timeframe, 50);
    double e2h = EMA_Indicator::get(in.symbol, in.timeframe, 200);

    return e21 < e50 && e50 < e2h;
  }

  static bool is_trend_bull(const Input_Trend_Follower &in) {
    double e21 = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double e50 = EMA_Indicator::get(in.symbol, in.timeframe, 50);
    double e2h = EMA_Indicator::get(in.symbol, in.timeframe, 200);

    return e21 > e50 && e50 > e2h;
  }

  static bool is_valid_count(const Input_Trend_Follower &in) {
    int c = get_pos_count(in);

    return c < in.count;
  }

  static void buy(const Input_Trend_Follower &in) {
    Order o = {};

    double a = ATR_Indicator::get(in.symbol, in.timeframe, in.atr_period);
    double e = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double r = a * in.atr_multiplier;
    int c = in.count - get_pos_count(in);

    for (int i = 1; i <= c; i++) {
      o.type = ORDER_TYPE_BUY;
      o.symbol = in.symbol;
      o.name = in.name;
      o.price_open = SymbolInfoDouble(in.symbol, SYMBOL_ASK);
      o.price_exit = o.price_open + r * i;
      o.price_stop = e - r;
      o.volume = in.volume;

      API::send_market_order(o);
    }
  }

  static void sell(const Input_Trend_Follower &in) {
    Order o = {};

    double a = ATR_Indicator::get(in.symbol, in.timeframe, in.atr_period);
    double e = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double r = a * in.atr_multiplier;
    int c = in.count - get_pos_count(in);

    for (int i = 1; i <= c; i++) {
      o.type = ORDER_TYPE_SELL;
      o.symbol = in.symbol;
      o.name = in.name;
      o.price_open = SymbolInfoDouble(in.symbol, SYMBOL_BID);
      o.price_exit = o.price_open - r * i;
      o.price_stop = e + r;
      o.volume = in.volume;

      API::send_market_order(o);
    }
  }

  static void trail_stop_downward(const Input_Trend_Follower &in) {
    Position ps[];

    Position_Manager::receive(ps, in.name);

    double a = ATR_Indicator::get(in.symbol, in.timeframe, in.atr_period);
    double e = EMA_Indicator::get(in.symbol, in.timeframe, 21);

    double r = a * in.atr_multiplier;
    double s = e + r;

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.price_stop <= s)
        continue;

      p.price_stop = s;

      API::update(p);
    }
  }

  static void trail_stop_upward(const Input_Trend_Follower &in) {
    Position ps[];

    Position_Manager::receive(ps, in.name);

    double a = ATR_Indicator::get(in.symbol, in.timeframe, in.atr_period);
    double e = EMA_Indicator::get(in.symbol, in.timeframe, 21);

    double r = a * in.atr_multiplier;
    double s = e - r;

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.price_stop >= s)
        continue;

      p.price_stop = s;

      API::update(p);
    }
  }

public:
  static void print(const Input_Trend_Follower &in) {
    double e21 = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double e50 = EMA_Indicator::get(in.symbol, in.timeframe, 50);
    double e2h = EMA_Indicator::get(in.symbol, in.timeframe, 200);
    double a = ATR_Indicator::get(in.symbol, in.timeframe, in.atr_period);
    double s = e21 - a * in.atr_multiplier;

    PrintFormat("%s | ATR: %.2f | SL: %.2f | E21: %.2f | E50: %.2f | E2H: %.2f",
                in.name, a, s, e21, e50, e2h);
  }

  static void run_bear(const Input_Trend_Follower &in) {
    trail_stop_downward(in);

    if (is_candle_sell(in) && is_crossdown(in) && is_htf_trend_bear(in) &&
        is_rsi_safe_sell(in) && is_trend_bear(in) && is_valid_count(in)) {
      sell(in);
    }
  }

  static void run_bull(const Input_Trend_Follower &in) {
    trail_stop_upward(in);

    if (is_candle_buy(in) && is_crossover(in) && is_htf_trend_bull(in) &&
        is_rsi_safe_buy(in) && is_trend_bull(in) && is_valid_count(in)) {
      buy(in);
    }
  }
};
