#include <Indicator\SMA_Indicator.mqh>
#include <Trading\API.mqh>

class MA_Line_Cross {
protected:
  static bool is_cross_dw(const Input_MACL &in) {
    string b = in.symbol;
    ENUM_TIMEFRAMES t = in.timeframe;
    int f = in.ma_fast_length;
    int s = in.ma_slow_length;

    double f1 = SMA_Indicator::get(b, t, f, 1);
    double f2 = SMA_Indicator::get(b, t, f, 2);

    double s1 = SMA_Indicator::get(b, t, s, 1);
    double s2 = SMA_Indicator::get(b, t, s, 2);

    return f2 >= s2 && f1 < s1;
  }

  static bool is_cross_up(const Input_MACL &in) {
    string b = in.symbol;
    ENUM_TIMEFRAMES t = in.timeframe;
    int f = in.ma_fast_length;
    int s = in.ma_slow_length;

    double f1 = SMA_Indicator::get(b, t, f, 1);
    double f2 = SMA_Indicator::get(b, t, f, 2);

    double s1 = SMA_Indicator::get(b, t, s, 1);
    double s2 = SMA_Indicator::get(b, t, s, 2);

    return f2 <= s2 && f1 > s1;
  }

  static bool is_valid_buy(const Input_MACL &in) {
    return is_cross_up(in) && is_valid_position_buy(in);
  }

  static bool is_valid_sell(const Input_MACL &in) {
    return is_cross_dw(in) && is_valid_position_sell(in);
  }

  static bool is_valid_position_buy(const Input_MACL &in) {
    Position ps[];

    API::receive(ps, in.name);

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.type == POSITION_TYPE_BUY)
        return false;
    }

    return true;
  }

  static bool is_valid_position_sell(const Input_MACL &in) {
    Position ps[];

    API::receive(ps, in.name);

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.type == POSITION_TYPE_SELL)
        return false;
    }

    return true;
  }

  static void buy(const Input_MACL &in) {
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

  static void sell(const Input_MACL &in) {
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
  static void run(const Input_MACL &in) {
    if (is_valid_buy(in)) {
      API::close_all(in.name);

      buy(in);

      return;
    }

    if (is_valid_sell(in)) {
      API::close_all(in.name);

      sell(in);

      return;
    }
  }
};
