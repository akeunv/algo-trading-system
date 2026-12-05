#include <Collection\Array.mqh>
#include <Trading\Enum_Type_Order.mqh>

struct Order {
  ENUM_TYPE_ORDER type;
  double price_exit;
  double price_open;
  double price_stop;
  double volume;
};

input(name = "Order Type") ENUM_TYPE_ORDER input_order_type = BUY;
input(name = "Count") int input_grid_count = 4;
input(name = "Price Max") double input_grid_price_max = 5400.0;
input(name = "Price Min") double input_grid_price_min = 4800.0;
input(name = "Price Stop") double input_grid_price_stop = 0.0;
input(name = "Reward") double input_grid_reward = 2.0;
input(name = "Volume") double input_grid_volume = 0.1;

int OnInit() {
  double d = input_grid_price_max - input_grid_price_min;
  double g = MathFloor(d / (input_grid_count - 1));

  for (double p = input_grid_price_min; p <= input_grid_price_max; p += g) {
    double d = MathAbs(p - input_grid_price_stop);
    Order o = {};

    o.price_exit = input_order_type == BUY ? p + input_grid_reward * d
                                           : p - input_grid_reward * d;
    o.price_open = p;
    o.price_stop = input_grid_price_stop;
    o.type = input_order_type;
    o.volume = input_grid_volume;

    transact_order(o);
  }

  return (INIT_SUCCEEDED);
}

ENUM_ORDER_TYPE convert(const ENUM_TYPE_ORDER in) {
  if (in == SELL)
    return ORDER_TYPE_SELL_LIMIT;

  return ORDER_TYPE_BUY_LIMIT;
}

double get_market_price() { return SymbolInfoDouble(Symbol(), SYMBOL_BID); }

double get_price_average(const Order &ins[]) {
  double s = 0.0;
  int c = ArraySize(ins);

  for (int i = 0; i < c; i++) {
    Order o = ins[i];
    s += o.price_open;
  }

  return MathFloor(s / c);
}

bool is_valid_order(const Order &in) {
  if (in.type == SELL)
    return in.price_open > get_market_price();

  return in.price_open < get_market_price();
}

void send_order_request(const Order &in) {
  MqlTradeRequest request = {};
  MqlTradeResult result = {};

  request.action = TRADE_ACTION_PENDING;
  request.symbol = _Symbol;
  request.volume = in.volume;
  request.type = convert(in.type);
  request.price = NormalizeDouble(in.price_open, 1);
  request.sl = NormalizeDouble(in.price_stop, 1);
  request.tp = NormalizeDouble(in.price_exit, 1);

  if (!OrderSend(request, result)) {
    PrintFormat("Order send error %d", GetLastError());
  } else {
    PrintFormat("Placed order - Open: %.1f | Exit: %.1f | Stop: %.1f | "
                "ORDER_VOLUME: %.2f",
                request.price, request.tp, request.sl, request.volume);
  }
}

void transact_order(const Order &in) {
  if (!is_valid_order(in))
    return;

  send_order_request(in);
}