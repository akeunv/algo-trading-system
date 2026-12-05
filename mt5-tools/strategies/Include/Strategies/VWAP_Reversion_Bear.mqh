#include <Indicator\VWAP_Indicator.mqh>
#include <Trading\API.mqh>

class VWAP_Reversion_Bear {
protected:
  static bool is_valid(const VWAP &ins[], const Input_VWAP &in) {
    return is_valid_candle(in) && is_valid_position(in) &&
           is_valid_distance(ins, in);
  }

  static bool is_valid_candle(const Input_VWAP &in) {
    double c = iClose(in.symbol, in.timeframe, 1);
    double o = iOpen(in.symbol, in.timeframe, 1);
    double h = iHigh(in.symbol, in.timeframe, 1);
    double l = iLow(in.symbol, in.timeframe, 1);
    double s = (h - l) / h * 100;

    return c < o && s >= in.candle_size;
  }

  static bool is_valid_distance(const VWAP &ins[], const Input_VWAP &in) {
    double h = iHigh(in.symbol, in.timeframe, 1);
    double v = VWAP_Indicator::get(ins, in.symbol, in.timeframe);
    double d = h - v;
    double t = v * in.distance * 0.01;

    return d > t;
  }

  static bool is_valid_position(const Input_VWAP &in) {
    return API::count_position(in.name) <= 0;
  }

  static void sell(const VWAP &ins[], const Input_VWAP &in) {
    for (int i = 1; i <= in.count; i++) {
      Order o = {};

      double m = SymbolInfoDouble(in.symbol, SYMBOL_BID);
      double r = m * in.risk * 0.01;

      o.type = ORDER_TYPE_SELL;
      o.symbol = in.symbol;
      o.name = in.name;
      o.volume = in.volume;
      o.price_open = m;
      o.price_exit = VWAP_Indicator::get(ins, in.symbol, in.timeframe);
      o.price_stop = m + r;

      API::send_market_order(o);
    }
  }

  static void trail(const Input_VWAP &in) {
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

public:
  static void run(const VWAP &ins[], const Input_VWAP &in) {
    trail(in);

    if (is_valid(ins, in) == false)
      return;

    sell(ins, in);
  }
};
