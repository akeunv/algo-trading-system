class Order {
private:
  double price_exit;
  double price_open;
  double volume;

public:
  Order() {}

  Order(double open, double exit, double size) {
    price_open = open;
    price_exit = exit;
    volume = size;
  }

  double get_price_exit() { return price_exit; }
  double get_price_open() { return price_open; }
  double get_volume() { return volume; }
};

static const double ORDER_VOLUME = 0.01;
static const int ORDER_COUNT = 5;

void OnStart() {
  int period = 20;
  double deviation = 2.0;

  int handle = iBands(_Symbol, PERIOD_D1, period, 0, deviation, PRICE_CLOSE);

  double band_bot[], band_mid[], band_top[];

  if (CopyBuffer(handle, 0, 0, 1, band_mid) <= 0 ||
      CopyBuffer(handle, 1, 0, 1, band_top) <= 0 ||
      CopyBuffer(handle, 2, 0, 1, band_bot) <= 0) {
    Print("Error copying band values");
    return;
  }

  double bot = band_bot[0];
  double mid = band_mid[0];
  double top = band_top[0];

  PrintFormat("Bot: %.1f | Mid: %.1f | Top: %.1f", bot, mid, top);

  double price_open_max = MathFloor(mid);
  double price_open_min = MathFloor(bot);
  double open_area_distance = price_open_max - price_open_min;
  double order_gap = MathFloor(open_area_distance / ORDER_COUNT);

  PrintFormat("Gap: %.1f", order_gap);
  PrintFormat("Count: %d", ORDER_COUNT);

  for (double p = price_open_min; p <= price_open_max; p += order_gap) {
    Order o = Order(p, 0, ORDER_VOLUME);
    transact_order(o);
  }
}

double get_market_price() { return SymbolInfoDouble(Symbol(), SYMBOL_BID); }

bool is_valid_order(Order &order) {
  double market_price = get_market_price();
  double price_open = order.get_price_open();

  return price_open < market_price;
}

void send_order_request(Order &order) {
  MqlTradeRequest request = {};
  MqlTradeResult result = {};

  request.action = TRADE_ACTION_PENDING;
  request.symbol = _Symbol;
  request.volume = order.get_volume();
  request.type = ORDER_TYPE_BUY_LIMIT;
  request.price = NormalizeDouble(order.get_price_open(), 1);
  request.tp = NormalizeDouble(order.get_price_exit(), 1);

  if (!OrderSend(request, result)) {
    PrintFormat("Order send error %d", GetLastError());
  } else {
    PrintFormat("Placed order - Open Price: %.1f | Exit Price: %.1f | "
                "ORDER_VOLUME: %.2f",
                request.price, request.tp, request.volume);
  }
}

void transact_order(Order &order) {
  if (!is_valid_order(order))
    return;

  send_order_request(order);
}