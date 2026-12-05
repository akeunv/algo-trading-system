#include <Indicator\EMA_Indicator.mqh>
#include <Indicator\RSI_Indicator.mqh>
#include <Trading\API.mqh>

class RSI_Count {
protected:
  static bool is_extreme_buy(const Input_RSI_Count &in) {
    double r = RSI_Indicator::get(in.symbol, in.timeframe, 14);

    return r >= in.overbuy;
  }

  static bool is_extreme_sell(const Input_RSI_Count &in) {
    double r = RSI_Indicator::get(in.symbol, in.timeframe, 14);

    return r <= in.oversell;
  }

  static bool is_valid_buy(const Input_RSI_Count &in) {
    return is_valid_position(in) && is_extreme_sell(in);
  }

  static bool is_valid_position(const Input_RSI_Count &in) {
    return API::count_position(in.name) < in.count;
  }

  static bool is_valid_sell(const Input_RSI_Count &in) {
    return is_valid_position(in) && is_extreme_buy(in);
  }

  static void buy(const Input_RSI_Count &in) {
    Order o = {};

    int c = in.count - API::count_position(in.name);
    double m = SymbolInfoDouble(in.symbol, SYMBOL_ASK);
    double r = m * in.risk * 0.01;
    double p = m * in.profit_gap * 0.01;

    for (int i = 1; i <= c; i++) {
      o.type = ORDER_TYPE_BUY;
      o.symbol = in.symbol;
      o.name = in.name;
      o.volume = in.volume;
      o.price_open = m;
      o.price_exit = m + p * i;
      o.price_stop = m - r;
    }

    API::send_market_order(o);
  }

  static void sell(const Input_RSI_Count &in) {
    Order o = {};

    int c = in.count - API::count_position(in.name);
    double m = SymbolInfoDouble(in.symbol, SYMBOL_BID);
    double r = m * in.risk * 0.01;
    double p = m * in.profit_gap * 0.01;

    for (int i = 1; i <= c; i++) {
      o.type = ORDER_TYPE_SELL;
      o.symbol = in.symbol;
      o.name = in.name;
      o.volume = in.volume;
      o.price_open = m;
      o.price_exit = m - p * i;
      o.price_stop = m + r;
    }

    API::send_market_order(o);
  }

  static void trail_up(const Input_RSI_Count &in) {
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

  static void trail_down(const Input_RSI_Count &in) {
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
  static void run_bear(const Input_RSI_Count &in) {
    trail_down(in);

    if (is_valid_sell(in) == false)
      return;

    sell(in);
  }

  static void run_bull(const Input_RSI_Count &in) {
    trail_up(in);

    if (is_valid_buy(in) == false)
      return;

    buy(in);
  }
};
