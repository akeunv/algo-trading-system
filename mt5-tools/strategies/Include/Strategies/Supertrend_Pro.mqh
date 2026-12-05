#include <Indicator\STP_Indicator.mqh>
#include <Trading\API.mqh>

class Supertrend_Pro {
protected:
  static bool is_valid_position_buy(const Input_STP &in) {
    Position ps[];

    API::receive(ps, in.name);

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.type == POSITION_TYPE_BUY)
        return false;
    }

    return true;
  }

  static bool is_valid_position_sell(const Input_STP &in) {
    Position ps[];

    API::receive(ps, in.name);

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.type == POSITION_TYPE_SELL)
        return false;
    }

    return true;
  }

  static bool is_valid_trade_buy(const Input_STP &in1, const STP &in2) {
    return STP_Indicator::is_crossed_up(in2) && is_valid_position_buy(in1);
  }

  static bool is_valid_trade_sell(const Input_STP &in1, const STP &in2) {
    return STP_Indicator::is_crossed_dw(in2) && is_valid_position_sell(in1);
  }

  static void buy(const Input_STP &in) {
    Order o = {};
    double m = SymbolInfoDouble(in.symbol, SYMBOL_ASK);

    o.type = ORDER_TYPE_BUY;
    o.symbol = in.symbol;
    o.name = in.name;
    o.volume = in.volume;
    o.price_open = m;
    o.price_exit = 0;
    o.price_stop = 0;

    API::send_market_order(o);
  }

  static void sell(const Input_STP &in) {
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

public:
  static void run(STP &io, const Input_STP &in) {
    if (is_valid_trade_buy(in, io)) {
      buy(in);
      STP_Indicator::reset_to_bull(io, in);
      return;
    }

    if (is_valid_trade_sell(in, io)) {
      sell(in);
      STP_Indicator::reset_to_bear(io, in);
      return;
    }
  }
};
