#include <Indicator\Supertrend_Indicator.mqh>
#include <Trading\API.mqh>

class Supertrend_Bear {
protected:
  static bool is_valid(const Input_Supertrend &in1, const Supertrend &in2) {
    return Supertrend_Indicator::is_crossed_dw(in2) && is_valid_position(in1);
  }

  static bool is_valid_position(const Input_Supertrend &in) {
    return API::count_position(in.name) <= 0;
  }

  static void sell(const Input_Supertrend &in) {
    Order o = {};
    double m = SymbolInfoDouble(in.symbol, SYMBOL_BID);

    o.type = ORDER_TYPE_SELL;
    o.symbol = in.symbol;
    o.name = in.name;
    o.volume = in.volume;
    o.price_open = m;
    o.price_exit = 0;
    o.price_stop = 0;

    API::send_market_order(o);
  }

  static void trail(const Input_Supertrend &in1, const Supertrend &in2) {
    if (API::count_position(in1.name) <= 0)
      return;
    if (Supertrend_Indicator::is_crossed_up(in2) == false)
      return;

    API::close_sell_all(in1.name);
  }

public:
  static void run(Supertrend &io, const Input_Supertrend &in) {
    trail(in, io);

    if (is_valid(in, io) == false)
      return;

    sell(in);
    Supertrend_Indicator::reset(io, in);
  }
};
