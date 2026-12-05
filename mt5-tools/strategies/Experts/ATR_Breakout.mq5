#include <Engine\GATR_Indicator.mqh>
#include <Engine\MA_Indicator.mqh>
#include <Trading\Enum_Type_Order.mqh>

struct Order {
  ENUM_TYPE_ORDER type;
  string name;
  double price_exit;
  double price_open;
  double price_stop;
  double reward;
  double volume;
};

input(name = "Reward") double input_reward = 1.8;
input(name = "Volume") double input_volume = 0.1;
input(name = "Interval Seconds") int input_interval_sec = 5;

int TIME_LAST_TRADE;

int OnInit() {
  EventSetTimer(input_interval_sec);

  return (INIT_SUCCEEDED);
}

void OnTimer() {
  ATR_Model a = {};
  MA_Model m = {};
  Order b = {};
  Order s = {};

  a.i.period = 20;
  a.i.at = NULL;
  a.i.symbol = _Symbol;
  a.i.timeframe = PERIOD_M15;

  GATR_Indicator::indicate(a);
  print(a);

  m.i.timeframe = PERIOD_M15;
  m.i.symbol = _Symbol;
  m.i.at = NULL;
  m.i.period = 20;
  m.i.shift = 0;

  MA_Indicator::indicate(m);
  print(m);

  b.type = BUY;
  b.reward = input_reward;
  b.volume = input_volume;
  b.name = "AB";

  s.type = SELL;
  s.reward = input_reward;
  s.volume = input_volume;
  s.name = "AS";

  int i = 60 * 5;
  int t = (int)TimeCurrent();

  if (t - TIME_LAST_TRADE < i)
    return;

  if (is_valid_buy(a, m, b) == true)
    buy(b);
  if (is_valid_sell(a, m, s) == true)
    sell(s);
}

ENUM_ORDER_TYPE convert(const ENUM_TYPE_ORDER t) {
  if (t == SELL)
    return ORDER_TYPE_SELL;

  return ORDER_TYPE_BUY;
}

bool is_valid_buy(const ATR_Model &in1, const MA_Model &in2, const Order &in3) {
  return is_valid_signal_buy(in1) && is_valid_range(in2, in3) &&
         is_valid_position(in3) && is_valid_candle_range_buy();
}

bool is_valid_sell(const ATR_Model &in1, const MA_Model &in2,
                   const Order &in3) {
  return is_valid_signal_sell(in1) && is_valid_market_sell(in2, in3) &&
         is_valid_position(in3) && is_valid_candle_range_sell();
}

bool is_valid_range(const MA_Model &in1, const Order &in2) {
  double h = iHigh(_Symbol, PERIOD_M15, 1);
  double l = iLow(_Symbol, PERIOD_M15, 1);
  double s = h - l;
  double p = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
  double d = MathAbs(p - in1.o.ema);

  return p < in1.o.ema || d < s;
}

bool is_valid_market_sell(const MA_Model &in1, const Order &in2) {
  double h = iHigh(_Symbol, PERIOD_M15, 1);
  double l = iLow(_Symbol, PERIOD_M15, 1);
  double s = h - l;
  double p = SymbolInfoDouble(_Symbol, SYMBOL_BID);
  double d = MathAbs(p - in1.o.ema);

  return p > in1.o.ema || d < s;
}

bool is_valid_position(const Order &in) {
  int count = PositionsTotal();
  ulong ticket = 0;

  for (int i = 0; i < count; i++) {
    if ((ticket = PositionGetTicket(i)) <= 0)
      continue;

    if (in.name == PositionGetString(POSITION_COMMENT))
      return false;
  }

  return true;
}

bool is_valid_candle_range_buy() {
  double c = iClose(_Symbol, PERIOD_M15, 1);
  double o = iOpen(_Symbol, PERIOD_M15, 1);
  double p = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

  return o <= p && p <= c;
}

bool is_valid_candle_range_sell() {
  double c = iClose(_Symbol, PERIOD_M15, 1);
  double o = iOpen(_Symbol, PERIOD_M15, 1);
  double p = SymbolInfoDouble(_Symbol, SYMBOL_BID);

  return c <= p && p <= o;
}

bool is_valid_signal_buy(const ATR_Model &in) {
  double c = iClose(_Symbol, PERIOD_M15, 1);
  double o = iOpen(_Symbol, PERIOD_M15, 1);
  double d = c - o;

  return d > in.o.atr;
}

bool is_valid_signal_sell(const ATR_Model &in) {
  double c = iClose(_Symbol, PERIOD_M15, 1);
  double o = iOpen(_Symbol, PERIOD_M15, 1);
  double d = o - c;

  return d > in.o.atr;
}

void print(const ATR_Model &in) {
  double c = iClose(_Symbol, PERIOD_M15, 1);
  double o = iOpen(_Symbol, PERIOD_M15, 1);
  double d = c - o;

  PrintFormat("ATR: %.2f | Subject: %.2f", in.o.atr, d);
}

void print(const MA_Model &in) {
  double h = iHigh(_Symbol, PERIOD_M15, 1);
  double l = iLow(_Symbol, PERIOD_M15, 1);
  double p = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
  double d = p - in.o.ema;
  double s = h - l;

  PrintFormat("EMA: %.2f | Distance: %.2f | Candle: %.2f | Market: %.2f",
              in.o.ema, d, s, p);
}

void print(const Order &in) {
  PrintFormat("%s | Open: %.2f | Exit: %.2f | STP: %.2f | VOL: %.2f | Name: %s",
              EnumToString(in.type), in.price_open, in.price_exit,
              in.price_stop, in.volume, in.name);
}

void send_order_request(const Order &in) {
  MqlTradeRequest request = {};
  MqlTradeResult result = {};

  request.action = TRADE_ACTION_DEAL;
  request.type_filling = ORDER_FILLING_IOC;
  request.symbol = _Symbol;
  request.volume = in.volume;
  request.comment = in.name;
  request.type = convert(in.type);
  request.price = NormalizeDouble(in.price_open, 2);
  request.sl = NormalizeDouble(in.price_stop, 2);
  request.tp = NormalizeDouble(in.price_exit, 2);

  if (!OrderSend(request, result)) {
    PrintFormat("Order send error %d", GetLastError());
    return;
  }

  PrintFormat("Placed order - Open: %.1f | Exit: %.1f | Stop: %.1f | "
              "ORDER_VOLUME: %.2f",
              request.price, request.tp, request.sl, request.volume);

  TIME_LAST_TRADE = (int)TimeCurrent();
}

void buy(Order &in) {
  double c = iClose(_Symbol, PERIOD_M15, 1);
  double l = iLow(_Symbol, PERIOD_M15, 1);
  double d = c - l;
  double r = d * 1.1;

  in.price_stop = c - r;
  in.price_exit = c + r * in.reward;
  in.price_open = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

  print(in);
  send_order_request(in);
}

void sell(Order &in) {
  double c = iClose(_Symbol, PERIOD_M15, 1);
  double h = iHigh(_Symbol, PERIOD_M15, 1);
  double d = h - c;
  double r = d * 1.1;

  in.price_stop = c + r;
  in.price_exit = c - r * in.reward;
  in.price_open = SymbolInfoDouble(_Symbol, SYMBOL_BID);

  print(in);
  send_order_request(in);
}
