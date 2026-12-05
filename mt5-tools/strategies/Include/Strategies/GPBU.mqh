#include <Trading\API.mqh>
#include <Trading\Position_Manager.mqh>

class GPBU {
protected:
  static double get_price_open(const Input_GP &in) {
    double m = SymbolInfoDouble(in.symbol, SYMBOL_ASK);
    int i = 1;

    for (double p = in.price_max; p >= in.price_min; i++) {
      double d = in.gap_o * 0.01 * i;
      p = p * (1 - d);

      if (p < m)
        return p;
    }

    return 0;
  }

  static bool is_valid(const Input_GP &in1, const Order &in2) {
    return is_valid_order(in2) && is_valid_position(in2) &&
           is_valid_price_open(in1, in2);
  }

  static bool is_valid_order(const Order &in) {
    return API::count_order(in.name) <= 0;
  }

  static bool is_valid_position(const Order &in) {
    return API::count_position(in.name) <= 0;
  }

  static bool is_valid_price_open(const Input_GP &in1, const Order &in2) {
    return in2.price_open <= in1.price_max && in2.price_open >= in1.price_min;
  }

  static void buy(const Input_GP &in) {
    Order o = {};

    double p = get_price_open(in);
    double s = p * (1 - in.gap_e * 0.01);
    datetime t = iTime(in.symbol, PERIOD_D1, 0);
    int e = PeriodSeconds(PERIOD_D1) + (int)t;

    o.type = ORDER_TYPE_BUY_LIMIT;
    o.symbol = in.symbol;
    o.expiry = (datetime)e;
    o.price_open = NormalizeDouble(p, 2);
    o.price_stop = NormalizeDouble(s, 2);
    o.price_exit = 0.0;
    o.volume = in.volume;
    o.name = StringFormat("%s %.2f", in.prefix, o.price_open);

    handle_order(in, o);
  }

  static void handle_order(const Input_GP &in1, const Order &in2) {
    if (is_valid(in1, in2) == false)
      return;

    API::send_limit_order(in2);
  }

public:
  static void manage_position(const Input_GP &in) {
    Position ps[];

    int c = API::receive(ps, in.prefix);

    if (c <= 0)
      return;

    Position_Manager::sort_by_price_open_desc(ps);

    for (int i = c - 1, j = 1; i >= 0; i--, j++) {
      Position p = ps[i];

      double d = in.gap_e * 0.01 * j;
      double e = p.price_open * (1 + d);

      if (e == p.price_exit)
        continue;

      p.price_exit = e;

      API::update(p);
    }
  }

  static void run(const Input_GP &in) { buy(in); }
};
