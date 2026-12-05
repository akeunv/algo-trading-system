#include <Trading\API.mqh>

class Inside_Bar_Bull {
protected:
  static double get_risk(const string name) {
    string s[];

    if (StringSplit(name, ' ', s) <= 0)
      return 0;
    if (ArraySize(s) < 2)
      return 0;

    return StringToDouble(s[1]);
  }

  static bool is_valid(const Input_ISB &in) {
    return is_bullish(in) && is_valid_isb(in) && is_valid_position(in);
  }

  static bool is_valid_isb(const Input_ISB &in) {
    double h1 = iHigh(in.symbol, in.timeframe, 1);
    double h2 = iHigh(in.symbol, in.timeframe, 2);
    double l1 = iLow(in.symbol, in.timeframe, 1);
    double l2 = iLow(in.symbol, in.timeframe, 2);

    return h1 < h2 && l1 > l2;
  }

  static bool is_bullish(const Input_ISB &in) {
    double c = iClose(in.symbol, in.timeframe, 1);
    double o = iOpen(in.symbol, in.timeframe, 1);

    return c > o;
  }

  static bool is_valid_position(const Input_ISB &in) {
    return API::count_position(in.prefix) <= 0;
  }

  static void buy(const Input_ISB &in) {
    Order o = {};

    double m = SymbolInfoDouble(in.symbol, SYMBOL_ASK);
    double r = m * in.percent_r * 0.01;
    string n = StringFormat("%s %.3f", in.prefix, r);

    o.type = ORDER_TYPE_BUY;
    o.symbol = in.symbol;
    o.name = n;
    o.volume = in.volume;
    o.price_open = m;
    o.price_exit = 0;
    o.price_stop = m - r;

    API::send_market_order(o);
  }

  static void trail(const Input_ISB &in) {
    Position ps[];

    if (API::receive(ps, in.prefix) <= 0)
      return;

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.price_stop >= p.price_open)
        continue;

      double h = iHigh(in.symbol, in.timeframe, 1);
      double r = get_risk(p.name);
      double s = h - r;

      if (s <= p.price_stop)
        continue;

      p.price_stop = s;

      API::update(p);
    }
  }

public:
  static void run(const Input_ISB &in) {
    trail(in);

    if (is_valid(in) == false)
      return;

    buy(in);
  }
};
