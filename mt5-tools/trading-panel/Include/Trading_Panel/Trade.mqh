#include <Indicator/ATR_Indicator.mqh>
#include <Trading/API.mqh>

class Trade {
protected:
  static datetime get_expiry(const Input_Trade_Panel &in) {
    return iTime(in.symbol, PERIOD_D1, 0) + PeriodSeconds(PERIOD_MN1);
  }

  static double get_average_open(const Input_Trade_Panel &in) {
    double s = in.price_max + in.price_min;

    return s / 2;
  }

  static double get_average_open(const string name) {
    string s[];

    if (StringSplit(name, ' ', s) <= 0)
      return 0.0;

    return StringToDouble(s[1]);
  }

  static double get_risk(const string name) {
    string s[];

    if (StringSplit(name, ' ', s) <= 0)
      return 0.0;

    return StringToDouble(s[2]);
  }

  static double get_stop_order_exit(const double base,
                                    const double profit_percent,
                                    const int factor) {
    if (MathAbs(profit_percent) <= 0)
      return 0;

    return base * (1 + profit_percent * factor);
  }

public:
  static void delete_order(const Input_Trade_Panel &in) {
    API::remove_all(in.prefix);
  }

  static void grid_buy(const Input_Trade_Panel &in) {
    double a = get_average_open(in);
    double d = in.price_max - in.price_min;
    double g = (d / (in.count - 1));
    double r = a - in.price_stop;
    string n = StringFormat("%s %.2f %.2f", in.prefix, a, r);

    for (double p = in.price_max, t = in.price_max + r; p >= in.price_min;
         p -= g, t += r) {
      Order o = {};

      o.type = ORDER_TYPE_BUY_LIMIT;
      o.symbol = _Symbol;
      o.expiry = get_expiry(in);
      o.price_open = p;
      o.price_exit = t;
      o.price_stop = in.price_stop;
      o.volume = in.volume;
      o.name = n;

      API::send_limit_order(o);
    }
  }

  static void calculate(const Input_Trade_Panel &in) {
    double a = get_average_open(in);
    double r = MathAbs(a - in.price_stop);
    double p = r / a * 100;

    PrintFormat("[Grid Calculation]");
    PrintFormat("AVG:   %.2f", a);
    PrintFormat("R:     %.2f (%.2f%%)", r, p);
    PrintFormat("BPB:   %.2f", in.price_max + r);
    PrintFormat("BPS:   %.2f", in.price_min - r);
  }

  static void close_position(const Input_Trade_Panel &in) {
    API::close_all(in.prefix);
  }

  static void info(const Input_Trade_Panel &in) {
    double c1 = iClose(in.symbol, PERIOD_D1, 1);

    double m1 = ATR_Indicator::get(in.symbol, PERIOD_M1, 1000);
    double m5 = ATR_Indicator::get(in.symbol, PERIOD_M5, 1000);
    double hq = ATR_Indicator::get(in.symbol, PERIOD_M15, 1000);
    double h1 = ATR_Indicator::get(in.symbol, PERIOD_H1, 1000);
    double h4 = ATR_Indicator::get(in.symbol, PERIOD_H4, 1000);
    double d1 = ATR_Indicator::get(in.symbol, PERIOD_D1, 200);

    PrintFormat("[ATR Info]");
    PrintFormat("M1:    %.2f (%.2f%%)", m1, m1 / c1 * 100);
    PrintFormat("M5:    %.2f (%.2f%%)", m5, m5 / c1 * 100);
    PrintFormat("HQ:    %.2f (%.2f%%)", hq, hq / c1 * 100);
    PrintFormat("H1:    %.2f (%.2f%%)", h1, h1 / c1 * 100);
    PrintFormat("H4:    %.2f (%.2f%%)", h4, h4 / c1 * 100);
    PrintFormat("D1:    %.2f (%.2f%%)", d1, d1 / c1 * 100);
  }

  static void limit_buy(const Input_Trade_Panel &in) {
    for (int i = 1; i <= in.count; i++) {
      Order o = {};

      o.type = ORDER_TYPE_BUY_LIMIT;
      o.symbol = _Symbol;
      o.name = in.prefix;
      o.expiry = get_expiry(in);
      o.price_open = in.price_open;
      o.price_exit = in.price_exit;
      o.price_stop = in.price_stop;
      o.volume = in.volume;

      API::send_limit_order(o);
    }
  }

  static void limit_sell(const Input_Trade_Panel &in) {
    for (int i = 1; i <= in.count; i++) {
      Order o = {};

      o.type = ORDER_TYPE_SELL_LIMIT;
      o.symbol = _Symbol;
      o.name = in.prefix;
      o.expiry = get_expiry(in);
      o.price_open = in.price_open;
      o.price_exit = in.price_exit;
      o.price_stop = in.price_stop;
      o.volume = in.volume;

      API::send_limit_order(o);
    }
  }

  static void market_buy(const Input_Trade_Panel &in) {
    for (int i = 1; i <= in.count; i++) {
      Order o = {};

      double m = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

      o.type = ORDER_TYPE_BUY;
      o.symbol = _Symbol;
      o.name = in.prefix;
      o.volume = in.volume;
      o.price_open = m;
      o.price_exit = in.price_exit;
      o.price_stop = in.price_stop;

      API::send_market_order(o);
    }
  }

  static void market_sell(const Input_Trade_Panel &in) {
    for (int i = 1; i <= in.count; i++) {
      Order o = {};

      double m = SymbolInfoDouble(_Symbol, SYMBOL_BID);

      o.type = ORDER_TYPE_SELL;
      o.symbol = _Symbol;
      o.name = in.prefix;
      o.volume = in.volume;
      o.price_open = m;
      o.price_exit = in.price_exit;
      o.price_stop = in.price_stop;

      API::send_market_order(o);
    }
  }

  static void print(const Order &in) {
    PrintFormat("%s | O: %.2f | E: %.2f | S: %.2f | V: %.2f", in.name,
                in.price_open, in.price_exit, in.price_stop, in.volume);
  }

  static void grid_sell(const Input_Trade_Panel &in) {
    double a = get_average_open(in);
    double d = in.price_max - in.price_min;
    double g = (d / (in.count - 1));
    double r = in.price_stop - a;
    string n = StringFormat("%s %.2f %.2f", in.prefix, a, r);

    for (double p = in.price_min, t = in.price_min - r; p <= in.price_max;
         p += g, t -= r) {
      Order o = {};

      o.type = ORDER_TYPE_SELL_LIMIT;
      o.symbol = _Symbol;
      o.expiry = get_expiry(in);
      o.price_open = p;
      o.price_exit = t;
      o.price_stop = in.price_stop;
      o.volume = in.volume;
      o.name = n;

      API::send_limit_order(o);
    }
  }

  static void stop_buy(const Input_Trade_Panel &in) {
    double m = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
    double b = m * (1 + in.radius_p);

    double s = in.risk_p > 0 ? b * (1 - in.risk_p) : 0;

    for (int i = 1; i <= in.count; i++) {
      Order o = {};

      o.type = ORDER_TYPE_BUY_STOP;
      o.symbol = _Symbol;
      o.name = in.prefix;
      o.expiry = get_expiry(in);
      o.price_open = b;
      o.price_exit = get_stop_order_exit(b, in.profit_p, i);
      o.price_stop = s;
      o.volume = in.volume;

      API::send_stop_order(o);
    }
  }

  static void stop_sell(const Input_Trade_Panel &in) {
    double m = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    double b = m * (1 - in.radius_p);

    double s = in.risk_p > 0 ? b * (1 + in.risk_p) : 0;

    for (int i = 1; i <= in.count; i++) {
      Order o = {};

      o.type = ORDER_TYPE_SELL_STOP;
      o.symbol = _Symbol;
      o.name = in.prefix;
      o.expiry = get_expiry(in);
      o.price_open = b;
      o.price_exit = get_stop_order_exit(b, in.profit_p * -1, i);
      o.price_stop = s;
      o.volume = in.volume;

      API::send_stop_order(o);
    }
  }

  static void trail_down(const Input_Trade_Panel &in) {
    Position ps[];

    if (API::receive(ps, in.prefix) <= 0)
      return;

    double a = get_average_open(ps[0].name);
    double m = SymbolInfoDouble(in.symbol, SYMBOL_ASK);
    double r = get_risk(ps[0].name);
    double w = MathFloor((a - m) / r);
    double s = a - r * (w - 1);

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.price_stop <= s)
        continue;

      p.price_stop = s;

      API::update(p);
    }
  }

  static void trail_up(const Input_Trade_Panel &in) {
    Position ps[];

    if (API::receive(ps, in.prefix) <= 0)
      return;

    double a = get_average_open(ps[0].name);
    double m = SymbolInfoDouble(in.symbol, SYMBOL_BID);
    double r = get_risk(ps[0].name);
    double w = MathFloor((m - a) / r);
    double s = a + r * (w - 1);

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.price_stop >= s)
        continue;

      p.price_stop = s;

      API::update(p);
    }
  }

  static void update_exit(const Input_Trade_Panel &in) {
    Position ps[];

    if (API::receive(ps, in.prefix) <= 0)
      return;

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      p.price_exit = in.price_exit;

      API::update(p);
    }
  }

  static void update_stop(const Input_Trade_Panel &in) {
    Position ps[];

    if (API::receive(ps, in.prefix) <= 0)
      return;

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      p.price_stop = in.price_stop;

      API::update(p);
    }
  }
};
