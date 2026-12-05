#include <Indicator\ATR_Indicator.mqh>
#include <Indicator\EMA_Indicator.mqh>
#include <Trading\API.mqh>
#include <Trading\Position_Manager.mqh>

class Grid_Dynamic {
protected:
  static bool is_trend_down(const Input_Grid_Dynamic &in) {
    double c = iClose(in.symbol, in.timeframe, 1);
    double e = EMA_Indicator::get(in.symbol, in.timeframe, 50);

    return c < e;
  }

  static bool is_trend_up(const Input_Grid_Dynamic &in) {
    double c = iClose(in.symbol, in.timeframe, 1);
    double e = EMA_Indicator::get(in.symbol, in.timeframe, 50);

    return c > e;
  }

  static bool is_valid_buy(const Input_Grid_Dynamic &in) {
    return is_trend_up(in) && is_valid_position_count(in);
  }

  static bool is_valid_order(const Order &in) {
    return API::count_order(in.name) <= 0;
  }

  static bool is_valid_position(const Order &in) {
    return API::count_position(in.name) <= 0;
  }

  static bool is_valid_open_price(const Input_Grid_Dynamic &in1,
                                  const Order &in2) {
    return in2.price_open < in1.price_max && in2.price_open > in1.price_min;
  }

  static bool is_valid_position_count(const Input_Grid_Dynamic &in) {
    return API::count_position(in.prefix) < in.count;
  }

  static bool is_valid_sell(const Input_Grid_Dynamic &in) {
    return is_trend_down(in) && is_valid_position_count(in);
  }

  static void calculate_buy(Input_Grid_Dynamic &io) {
    double atr = ATR_Indicator::get(io.symbol, io.timeframe, 14);
    double e21 = EMA_Indicator::get(io.symbol, io.timeframe, 21);
    double e50 = EMA_Indicator::get(io.symbol, io.timeframe, 50);
    double d = e21 + atr - e50;
    datetime t = iTime(io.symbol, io.timeframe, 0);
    int x = PeriodSeconds(io.timeframe) + (int)t;
    int c = io.count - API::count_position(io.prefix);

    io.gap_o = MathFloor(d / (c - 1));
    io.gap_e = atr * 0.5;
    io.price_max = e21 + atr;
    io.price_min = e50;
    io.expiry = (datetime)x;
  }

  static void calculate_sell(Input_Grid_Dynamic &io) {
    double atr = ATR_Indicator::get(io.symbol, io.timeframe, 14);
    double e21 = EMA_Indicator::get(io.symbol, io.timeframe, 21);
    double e50 = EMA_Indicator::get(io.symbol, io.timeframe, 50);
    double d = e50 - e21 - atr;
    datetime t = iTime(io.symbol, io.timeframe, 0);
    int x = PeriodSeconds(io.timeframe) + (int)t;
    int c = io.count - API::count_position(io.prefix);

    io.gap_o = MathFloor(d / (c - 1));
    io.gap_e = atr * 0.5;
    io.price_max = e50;
    io.price_min = e21 - atr;
    io.expiry = (datetime)x;
  }

  static void buy(const Input_Grid_Dynamic &in) {
    Order o = {};

    double p = SymbolInfoDouble(in.symbol, SYMBOL_ASK);
    double m = MathMod(p, in.gap_o);

    o.type = ORDER_TYPE_BUY_LIMIT;
    o.symbol = in.symbol;
    o.expiry = in.expiry;
    o.price_open = p - m;
    o.price_exit = 0.0;
    o.price_stop = 0.0;
    o.volume = in.volume;
    o.name = StringFormat("%s %.2f", in.prefix, o.price_open);

    handle_order_buy(in, o);
  }

  static void handle_order_buy(const Input_Grid_Dynamic &in1,
                               const Order &in2) {
    if (is_valid_order(in2) == false || is_valid_position(in2) == false ||
        is_valid_open_price(in1, in2) == false) {
      return;
    }

    if (API::count_order(in1.prefix) > 0)
      API::remove_all(in1.prefix);

    API::send_limit_order(in2);
  }

  static void handle_order_sell(const Input_Grid_Dynamic &in1,
                                const Order &in2) {
    if (is_valid_order(in2) == false || is_valid_position(in2) == false ||
        is_valid_open_price(in1, in2) == false) {
      return;
    }

    if (API::count_order(in1.prefix) > 0)
      API::remove_all(in1.prefix);

    API::send_limit_order(in2);
  }

  static void manage_risk_bear(const Input_Grid_Dynamic &in) {
    if (is_trend_up(in) == false)
      return;

    API::close_sell_all(in.prefix);
    API::remove_all(in.prefix);
  }

  static void manage_risk_bull(const Input_Grid_Dynamic &in) {
    if (is_trend_down(in) == false)
      return;

    API::close_buy_all(in.prefix);
    API::remove_all(in.prefix);
  }

  static void sell(const Input_Grid_Dynamic &in) {
    Order o = {};

    double p = SymbolInfoDouble(in.symbol, SYMBOL_BID);
    double m = MathMod(p, in.gap_o);

    o.type = ORDER_TYPE_SELL_LIMIT;
    o.symbol = in.symbol;
    o.expiry = in.expiry;
    o.price_open = p - m + in.gap_o;
    o.price_exit = 0.0;
    o.price_stop = 0.0;
    o.volume = in.volume;
    o.name = StringFormat("%s %.2f", in.prefix, o.price_open);

    handle_order_sell(in, o);
  }

public:
  static void run_bear(Input_Grid_Dynamic &in) {
    manage_risk_bear(in);

    calculate_sell(in);

    if (is_valid_sell(in))
      sell(in);
  }

  static void run_bull(Input_Grid_Dynamic &in) {
    manage_risk_bull(in);

    calculate_buy(in);

    if (is_valid_buy(in))
      buy(in);
  }
};
