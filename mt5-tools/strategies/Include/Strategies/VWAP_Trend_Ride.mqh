#include <Indicator\ATR_Indicator.mqh>
#include <Indicator\EMA_Indicator.mqh>
#include <Indicator\VLA_Indicator.mqh>
#include <Indicator\VWAP_Indicator.mqh>
#include <Trading\API.mqh>

class VWAP_Trend_Ride {
protected:
  static bool is_cross_down(const VWAP &ins[], const Input_VWAP_Ride &in) {
    double c = iClose(in.symbol, in.timeframe, 1);
    double h = iHigh(in.symbol, in.timeframe, 1);
    double v = VWAP_Indicator::get(ins, in.symbol, in.timeframe);

    return v > c && v < h;
  }

  static bool is_cross_over(const VWAP &ins[], const Input_VWAP_Ride &in) {
    double c = iClose(in.symbol, in.timeframe, 1);
    double l = iLow(in.symbol, in.timeframe, 1);
    double v = VWAP_Indicator::get(ins, in.symbol, in.timeframe);

    return v < c && v > l;
  }

  static bool is_candle_bear(const Input_VWAP_Ride &in) {
    double c = iClose(in.symbol, in.timeframe, 1);
    double o = iOpen(in.symbol, in.timeframe, 1);

    return c < o;
  }

  static bool is_candle_bull(const Input_VWAP_Ride &in) {
    double c = iClose(in.symbol, in.timeframe, 1);
    double o = iOpen(in.symbol, in.timeframe, 1);

    return c > o;
  }

  static bool is_trend_down(const VWAP &ins[], const Input_VWAP_Ride &in) {
    double e = EMA_Indicator::get(in.symbol, in.timeframe, 21, 0);
    double v = VWAP_Indicator::get(ins, in.symbol, in.timeframe);

    return e < v;
  }

  static bool is_trend_up(const VWAP &ins[], const Input_VWAP_Ride &in) {
    double e = EMA_Indicator::get(in.symbol, in.timeframe, 21, 0);
    double v = VWAP_Indicator::get(ins, in.symbol, in.timeframe);

    return e > v;
  }

  static bool is_valid_candle(const Input_VWAP_Ride &in) {
    double a = ATR_Indicator::get(in.symbol, in.timeframe, in.atr_period);

    double h = iHigh(in.symbol, in.timeframe, 1);
    double l = iLow(in.symbol, in.timeframe, 1);
    double d = h - l;

    return d > a;
  }

  static bool is_valid_volume(const Input_VWAP_Ride &in) {
    double a = VLA_Indicator::get(in.symbol, in.timeframe, 200);
    double v = (double)iVolume(in.symbol, in.timeframe, 1);

    return v >= a;
  }

  static bool is_valid_bear(const VWAP &ins[], const Input_VWAP_Ride &in) {
    return is_valid_candle(in) && is_candle_bear(in) && is_valid_volume(in) &&
           is_valid_position(in) && is_cross_down(ins, in);
  }

  static bool is_valid_bull(const VWAP &ins[], const Input_VWAP_Ride &in) {
    return is_valid_candle(in) && is_candle_bull(in) && is_valid_volume(in) &&
           is_valid_position(in) && is_cross_over(ins, in);
  }

  static bool is_valid_position(const Input_VWAP_Ride &in) {
    return API::count_position(in.name) <= 0;
  }

  static void buy(const Input_VWAP_Ride &in) {
    for (int i = 1; i <= in.count; i++) {
      Order o = {};

      double m = SymbolInfoDouble(in.symbol, SYMBOL_ASK);
      double r = m * in.risk * 0.01;

      o.type = ORDER_TYPE_BUY;
      o.symbol = in.symbol;
      o.name = in.name;
      o.volume = in.volume;
      o.price_open = m;
      o.price_exit = m + r * i;
      o.price_stop = m - r;

      API::send_market_order(o);
    }
  }

  static void sell(const Input_VWAP_Ride &in) {
    for (int i = 1; i <= in.count; i++) {
      Order o = {};

      double m = SymbolInfoDouble(in.symbol, SYMBOL_BID);
      double r = m * in.risk * 0.01;

      o.type = ORDER_TYPE_SELL;
      o.symbol = in.symbol;
      o.name = in.name;
      o.volume = in.volume;
      o.price_open = m;
      o.price_exit = m - r * i;
      o.price_stop = m + r;

      API::send_market_order(o);
    }
  }

  static void trail_down(const Input_VWAP_Ride &in) {
    Position ps[];

    if (API::receive(ps, in.name) <= 0)
      return;

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.price_stop <= p.price_open)
        continue;

      double m = SymbolInfoDouble(in.symbol, SYMBOL_ASK);
      double r = p.price_stop - p.price_open;
      double b = p.price_open - r;

      if (b < m)
        continue;

      p.price_stop = p.price_open;

      API::update(p);
    }
  }

  static void trail_up(const Input_VWAP_Ride &in) {
    Position ps[];

    if (API::receive(ps, in.name) <= 0)
      return;

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.price_stop >= p.price_open)
        continue;

      double m = SymbolInfoDouble(in.symbol, SYMBOL_BID);
      double r = p.price_open - p.price_stop;
      double b = p.price_open + r;

      if (b > m)
        continue;

      p.price_stop = p.price_open;

      API::update(p);
    }
  }

public:
  static void run_bear(const VWAP &ins[], const Input_VWAP_Ride &in) {
    trail_down(in);

    if (is_valid_bear(ins, in) == false)
      return;

    sell(in);
  }

  static void run_bull(const VWAP &ins[], const Input_VWAP_Ride &in) {
    trail_up(in);

    if (is_valid_bull(ins, in) == false)
      return;

    buy(in);
  }
};
