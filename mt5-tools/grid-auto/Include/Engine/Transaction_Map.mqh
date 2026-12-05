#include <Model\Model.mqh>

class Transaction_Map {
private:
  static void map(MqlTradeRequest &out, const Order_Model &in) {
    out.symbol = in.symbol;
    out.price = in.price_open;
    out.sl = in.price_stop;
    out.tp = in.price_exit;
    out.volume = in.volume;
    out.comment = in.name;
  }

public:
  static void map_limit_buy(MqlTradeRequest &out, const Order_Model &in) {
    map(out, in);

    out.action = TRADE_ACTION_PENDING;
    out.type = ORDER_TYPE_BUY_LIMIT;
    out.type_time = ORDER_TIME_SPECIFIED;
    out.expiration = in.expiry;
  }

  static void map_limit_sell(MqlTradeRequest &out, const Order_Model &in) {
    map(out, in);

    out.action = TRADE_ACTION_PENDING;
    out.type = ORDER_TYPE_SELL_LIMIT;
    out.type_time = ORDER_TIME_SPECIFIED;
    out.expiration = in.expiry;
  }

  static void map_market_buy(MqlTradeRequest &out, const Order_Model &in) {
    map(out, in);

    out.action = TRADE_ACTION_DEAL;
    out.type = ORDER_TYPE_BUY;
  }

  static void map_market_sell(MqlTradeRequest &out, const Order_Model &in) {
    map(out, in);

    out.action = TRADE_ACTION_DEAL;
    out.type = ORDER_TYPE_SELL;
  }
};
