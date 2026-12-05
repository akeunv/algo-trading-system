#include <Indicator\ATR_Indicator.mqh>
#include <Indicator\EMA_Indicator.mqh>
#include <Trading\API.mqh>
#include <Trading\Strategy_Input.mqh>

class Wave {
protected:
  static datetime get_expiry(const Input_Wave &in) {
    datetime t = iTime(in.symbol, in.timeframe, 0);
    int e = PeriodSeconds(in.timeframe) + (int)t;

    return (datetime)e;
  }

  static int get_count(const string name) {
    int co = API::count_order(name);
    int cp = API::count_position(name);

    return co + cp;
  }

  static bool is_crossdown(const Input_Wave &in) {
    double e21 = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double e2h = EMA_Indicator::get(in.symbol, in.timeframe, 200);

    return e21 < e2h;
  }

  static bool is_crossup(const Input_Wave &in) {
    double e21 = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double e2h = EMA_Indicator::get(in.symbol, in.timeframe, 200);

    return e21 > e2h;
  }

  static bool is_trend_down(const Input_Wave &in) {
    double e21 = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double e50 = EMA_Indicator::get(in.symbol, in.timeframe, 50);
    double e2h = EMA_Indicator::get(in.symbol, in.timeframe, 200);

    return e21 < e50 && e50 < e2h;
  }

  static bool is_trend_up(const Input_Wave &in) {
    double e21 = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double e50 = EMA_Indicator::get(in.symbol, in.timeframe, 50);
    double e2h = EMA_Indicator::get(in.symbol, in.timeframe, 200);

    return e21 > e50 && e50 > e2h;
  }

  static bool is_valid_buy(const Input_Wave &in) {
    return is_trend_up(in) && is_valid_count(in);
  }

  static bool is_valid_count(const Input_Wave &in) {
    return API::count_position(in.name) < in.count;
  }

  static bool is_valid_sell(const Input_Wave &in) {
    return is_trend_down(in) && is_valid_count(in);
  }

  static void buy(const Input_Wave &in) {
    double a = ATR_Indicator::get(in.symbol, in.timeframe, 14);
    double m = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double r = a * in.atr_mlt;
    datetime t = iTime(in.symbol, in.timeframe, 0);
    int e = PeriodSeconds(in.timeframe) + (int)t;
    int c = in.count - get_count(in.name);

    for (int i = 1; i <= c; i++) {
      Order o = {};

      o.type = ORDER_TYPE_BUY_LIMIT;
      o.symbol = in.symbol;
      o.expiry = (datetime)e;
      o.price_open = m;
      o.price_exit = m + r * i;
      o.price_stop = m - r;
      o.volume = in.volume;
      o.name = in.name;

      API::send_limit_order(o);
    }
  }

  static void manage_risk_bear(const Input_Wave &in) {
    if (is_crossup(in) == false)
      return;

    API::close_sell_all(in.name);
    API::remove_all(in.name);
  }

  static void manage_risk_bull(const Input_Wave &in) {
    if (is_crossdown(in) == false)
      return;

    API::close_buy_all(in.name);
    API::remove_all(in.name);
  }

  static void sell(const Input_Wave &in) {
    double a = ATR_Indicator::get(in.symbol, in.timeframe, 14);
    double m = EMA_Indicator::get(in.symbol, in.timeframe, 21);
    double r = a * in.atr_mlt;
    datetime t = iTime(in.symbol, in.timeframe, 0);
    int e = PeriodSeconds(in.timeframe) + (int)t;
    int c = in.count - get_count(in.name);

    for (int i = 1; i <= c; i++) {
      Order o = {};

      o.type = ORDER_TYPE_SELL_LIMIT;
      o.symbol = in.symbol;
      o.expiry = (datetime)e;
      o.price_open = m;
      o.price_exit = m - r * i;
      o.price_stop = m + r;
      o.volume = in.volume;
      o.name = in.name;

      API::send_limit_order(o);
    }
  }

  static void trail_down(const Input_Wave &in) {
    Position ps[];

    if (API::receive(ps, in.name) <= 0)
      return;

    double a = ATR_Indicator::get(in.symbol, in.timeframe, 14);
    double e = EMA_Indicator::get(in.symbol, in.timeframe, 21, 0);
    double r = a * in.atr_mlt;

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];
      double s = e + r;

      if (p.price_stop <= s)
        continue;

      p.price_stop = s;

      API::update(p);
    }
  }

  static void trail_up(const Input_Wave &in) {
    Position ps[];

    if (API::receive(ps, in.name) <= 0)
      return;

    double a = ATR_Indicator::get(in.symbol, in.timeframe, 14);
    double e = EMA_Indicator::get(in.symbol, in.timeframe, 21, 0);
    double r = a * in.atr_mlt;

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];
      double s = e - r;

      if (p.price_stop >= s)
        continue;

      p.price_stop = s;

      API::update(p);
    }
  }

  static void update_order_buy(const Input_Wave &in) {
    Order os[];

    API::receive(os, in.name);

    double a = ATR_Indicator::get(_Symbol, PERIOD_H4, 14);
    double e = EMA_Indicator::get(_Symbol, PERIOD_H4, 21, 0);
    double r = a * in.atr_mlt;

    for (int i = 0; i < ArraySize(os); i++) {
      Order o = os[i];

      if (o.price_open <= a)
        continue;

      o.type = ORDER_TYPE_BUY_LIMIT;
      o.symbol = in.symbol;
      o.expiry = get_expiry(in);
      o.price_open = e;
      o.price_exit = e + r * i;
      o.price_stop = e - r;
      o.volume = in.volume;
      o.name = in.name;

      API::update(o);
    }
  }

  static void update_order_sell(const Input_Wave &in) {
    Order os[];

    API::receive(os, in.name);

    double a = ATR_Indicator::get(_Symbol, PERIOD_H4, 14);
    double e = EMA_Indicator::get(_Symbol, PERIOD_H4, 21, 0);
    double r = a * in.atr_mlt;

    for (int i = 0; i < ArraySize(os); i++) {
      Order o = os[i];

      if (o.price_open <= a)
        continue;

      o.type = ORDER_TYPE_SELL_LIMIT;
      o.symbol = in.symbol;
      o.expiry = get_expiry(in);
      o.price_open = e;
      o.price_exit = e - r * i;
      o.price_stop = e + r;
      o.volume = in.volume;
      o.name = in.name;

      API::update(o);
    }
  }

public:
  static void run_bear(const Input_Wave &in) {
    if (is_valid_sell(in))
      sell(in);

    manage_risk_bear(in);
    update_order_sell(in);
    trail_down(in);
  }

  static void run_bull(const Input_Wave &in) {
    if (is_valid_buy(in))
      buy(in);

    manage_risk_bull(in);
    update_order_buy(in);
    trail_up(in);
  }
};
