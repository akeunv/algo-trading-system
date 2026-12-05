#include <Engine\Transaction_Map.mqh>
#include <Test\Test.mqh>

class Transaction_Map_Test {
private:
  static Order_Model init_order() {
    Order_Model out = {};

    out.name = "T 4000.000";
    out.symbol = "XAUUSD";
    // clang-format off
    out.expiry = D'2100-12-31';
    // clang-format on
    out.price_open = 4000.0;
    out.price_exit = 4010.0;
    out.volume = 0.1;

    return out;
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {
        test_limit_buy_action,  test_limit_buy_type,  test_limit_buy_type_time,
        test_limit_sell_action, test_limit_sell_type, test_limit_sell_type_time,
        test_market_buy_action, test_market_buy_type, test_market_sell_action,
        test_market_sell_type,  test_fields_copied};

    return Test::run(tests, Test_Config("Transaction Map Test", detail));
  }

  static Test_Result *test_limit_buy_action() {
    MqlTradeRequest r = {};
    Transaction_Map::map_limit_buy(r, init_order());

    return Test::assert(r.action, TRADE_ACTION_PENDING,
                        "test_limit_buy_action");
  }

  static Test_Result *test_limit_buy_type() {
    MqlTradeRequest r = {};
    Transaction_Map::map_limit_buy(r, init_order());

    return Test::assert(r.type, ORDER_TYPE_BUY_LIMIT, "test_limit_buy_type");
  }

  static Test_Result *test_limit_buy_type_time() {
    MqlTradeRequest r = {};
    Transaction_Map::map_limit_buy(r, init_order());

    return Test::assert(r.type_time, ORDER_TIME_SPECIFIED,
                        "test_limit_buy_type_time");
  }

  static Test_Result *test_limit_sell_action() {
    MqlTradeRequest r = {};
    Transaction_Map::map_limit_sell(r, init_order());

    return Test::assert(r.action, TRADE_ACTION_PENDING,
                        "test_limit_sell_action");
  }

  static Test_Result *test_limit_sell_type() {
    MqlTradeRequest r = {};
    Transaction_Map::map_limit_sell(r, init_order());

    return Test::assert(r.type, ORDER_TYPE_SELL_LIMIT, "test_limit_sell_type");
  }

  static Test_Result *test_limit_sell_type_time() {
    MqlTradeRequest r = {};
    Transaction_Map::map_limit_sell(r, init_order());

    return Test::assert(r.type_time, ORDER_TIME_SPECIFIED,
                        "test_limit_sell_type_time");
  }

  static Test_Result *test_market_buy_action() {
    MqlTradeRequest r = {};
    Transaction_Map::map_market_buy(r, init_order());

    return Test::assert(r.action, TRADE_ACTION_DEAL, "test_market_buy_action");
  }

  static Test_Result *test_market_buy_type() {
    MqlTradeRequest r = {};
    Transaction_Map::map_market_buy(r, init_order());

    return Test::assert(r.type, ORDER_TYPE_BUY, "test_market_buy_type");
  }

  static Test_Result *test_market_sell_action() {
    MqlTradeRequest r = {};
    Transaction_Map::map_market_sell(r, init_order());

    return Test::assert(r.action, TRADE_ACTION_DEAL, "test_market_sell_action");
  }

  static Test_Result *test_market_sell_type() {
    MqlTradeRequest r = {};
    Transaction_Map::map_market_sell(r, init_order());

    return Test::assert(r.type, ORDER_TYPE_SELL, "test_market_sell_type");
  }

  static Test_Result *test_fields_copied() {
    Order_Model o = init_order();
    MqlTradeRequest r = {};
    Transaction_Map::map_limit_buy(r, o);

    bool copied = r.symbol == o.symbol && r.price == o.price_open &&
                  r.tp == o.price_exit && r.volume == o.volume &&
                  r.comment == o.name && r.expiration == o.expiry;

    return Test::assert(copied, true, "test_fields_copied");
  }
};
