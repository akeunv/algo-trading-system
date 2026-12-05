#include <Indicator\EMA_Indicator.mqh>
#include <Indicator\RSI_Indicator.mqh>
#include <Trading\Enum_Type_Order.mqh>
#include <Trading\Position_Manager.mqh>

class Burst {
protected:
  static double get_market_price_median() {
    double a = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
    double b = SymbolInfoDouble(_Symbol, SYMBOL_BID);

    return (a + b) / 2;
  }

  static bool is_overbought() {
    double rsi = RSI_Indicator::get(_Symbol, PERIOD_M15, 14);

    return rsi >= 70;
  }

  static bool is_oversold() {
    double rsi = RSI_Indicator::get(_Symbol, PERIOD_M15, 14);

    return rsi <= 30;
  }

  static bool is_valid_candle_range_buy() {
    double c = iClose(_Symbol, PERIOD_M15, 1);
    double o = iOpen(_Symbol, PERIOD_M15, 1);
    double p = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

    return o <= p && p <= c;
  }

  static bool is_valid_candle_range_sell() {
    double c = iClose(_Symbol, PERIOD_M15, 1);
    double o = iOpen(_Symbol, PERIOD_M15, 1);
    double p = SymbolInfoDouble(_Symbol, SYMBOL_BID);

    return c <= p && p <= o;
  }

  static bool is_valid_ema_range(const Input_Burst &in) {
    double e = EMA_Indicator::get(_Symbol, PERIOD_M15, 20);
    double p = get_market_price_median();
    double h = p / (1 - in.burst_percent);
    double l = p * (1 - in.burst_percent);

    return l <= p && p <= h;
  }

  static bool is_valid_market_range_buy(const Input_Burst &in) {
    return is_valid_ema_range(in) || is_oversold();
  }

  static bool is_valid_market_range_sell(const Input_Burst &in) {
    return is_valid_ema_range(in) || is_overbought();
  }

  static bool is_valid_position(const Order &in) {
    int c = PositionsTotal();
    ulong t = 0;

    for (int i = 0; i < c; i++) {
      if ((t = PositionGetTicket(i)) <= 0)
        continue;

      if (in.name == PositionGetString(POSITION_COMMENT))
        return false;
    }

    return true;
  }

  static bool is_valid_signal_buy(const Input_Burst &in) {
    double c = iClose(_Symbol, PERIOD_M15, 1);
    double o = iOpen(_Symbol, PERIOD_M15, 1);
    double s = c - o;
    double p = s / o;

    return p >= in.burst_percent;
  }

  static bool is_valid_signal_sell(const Input_Burst &in) {
    double c = iClose(_Symbol, PERIOD_M15, 1);
    double o = iOpen(_Symbol, PERIOD_M15, 1);
    double s = o - c;
    double p = s / o;

    return p >= in.burst_percent;
  }

  static void print(const Order &in) {
    PrintFormat(
        "%s | Open: %.2f | Exit: %.2f | STP: %.2f | VOL: %.2f | Name: %s",
        EnumToString(in.type), in.price_open, in.price_exit, in.price_stop,
        in.volume, in.name);
  }

  static void send_order_request(const Order &in, datetime &time_stamp) {
    MqlTradeRequest request = {};
    MqlTradeResult result = {};

    request.action = TRADE_ACTION_DEAL;
    request.type_filling = ORDER_FILLING_IOC;
    request.symbol = _Symbol;
    request.volume = in.volume;
    request.comment = in.name;
    request.type = in.type;
    request.price = NormalizeDouble(in.price_open, 2);
    request.sl = NormalizeDouble(in.price_stop, 2);
    request.tp = NormalizeDouble(in.price_exit, 2);

    if (OrderSend(request, result) == false) {
      PrintFormat("Order send error %d", GetLastError());
      return;
    }

    PrintFormat("Placed order - Open: %.1f | Exit: %.1f | Stop: %.1f | "
                "ORDER_VOLUME: %.2f",
                request.price, request.tp, request.sl, request.volume);

    time_stamp = iTime(_Symbol, PERIOD_M15, 1);
  }

public:
  static bool is_valid_buy(const Input_Burst &in1, const Order &in2) {
    return is_valid_signal_buy(in1) && is_valid_position(in2) &&
           is_valid_market_range_buy(in1) && is_valid_candle_range_buy();
  }

  static bool is_valid_sell(const Input_Burst &in1, const Order &in2) {
    return is_valid_signal_sell(in1) && is_valid_position(in2) &&
           is_valid_market_range_sell(in1) && is_valid_candle_range_sell();
  }

  static void buy(Order &io, datetime &time_stamp) {
    double c = iClose(_Symbol, PERIOD_M15, 1);
    double l = iLow(_Symbol, PERIOD_M15, 1);
    double d = c - l;
    double r = d * 1.1;
    double g = (io.reward - 1.0) / (io.count - 1);

    for (double i = 1.0; i <= io.reward; i += g) {
      io.price_stop = c - r;
      io.price_exit = c + r * i;
      io.price_open = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

      print(io);
      send_order_request(io, time_stamp);
    }
  }

  static void manage_position_buy(const string prefix) {
    Position ps[];

    Position_Manager::receive(ps, prefix);

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.price_stop >= p.price_open)
        continue;

      double m = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      double r = p.price_exit - p.price_stop;
      double w = p.price_open + r;

      if (m >= w) {
        p.price_stop = p.price_open;
        Position_Manager::update(p);
      }
    }
  }

  static void manage_position_sell(const string prefix) {
    Position ps[];

    Position_Manager::receive(ps, prefix);

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.price_stop <= p.price_open)
        continue;

      double m = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      double r = p.price_stop - p.price_open;
      double w = p.price_open - r;

      if (m <= w) {
        p.price_stop = p.price_open;
        Position_Manager::update(p);
      }
    }
  }

  static void print(const Input_Burst &in) {
    double c = iClose(_Symbol, PERIOD_M15, 1);
    double o = iOpen(_Symbol, PERIOD_M15, 1);

    double b = o / (1 - in.burst_percent);
    double s = o * (1 - in.burst_percent);
    ENUM_TYPE_ORDER d = c >= o ? BUY : SELL;

    double e = EMA_Indicator::get(_Symbol, PERIOD_M15, 20);
    double p = get_market_price_median();
    double h = p / (1 - in.burst_percent);
    double l = p * (1 - in.burst_percent);

    double r = RSI_Indicator::get(_Symbol, PERIOD_M15, 14);

    PrintFormat(
        "THRSH: %.2f | SUB: %.2f | DIR: %s | RH: %.2f | RL: %.2f | RSI: %.2f",
        d == BUY ? b : s, c, EnumToString(d), h, l, r);
  }

  static void sell(Order &in, datetime &time_stamp) {
    double c = iClose(_Symbol, PERIOD_M15, 1);
    double h = iHigh(_Symbol, PERIOD_M15, 1);
    double d = h - c;
    double r = d * 1.1;
    double g = (in.reward - 1.0) / (in.count - 1);

    for (double i = 1.0; i <= in.reward; i += g) {
      in.price_stop = c + r;
      in.price_exit = c - r * i;
      in.price_open = SymbolInfoDouble(_Symbol, SYMBOL_BID);

      print(in);
      send_order_request(in, time_stamp);
    }
  }
};