#include <Indicator\EMA_Indicator.mqh>
#include <Model\Model.mqh>
#include <Trading\API.mqh>
#include <Trading\Strategy_Input.mqh>

class Risk_Manager {
protected:
  static bool is_stop_out_buy(const Model &in) {
    const string s = in.requirement.price_min;
    const ENUM_TIMEFRAMES t = in.calculation.timeframe;
    const double l = iLow(s, t, 0);

    return s <= l;
  }

  static bool is_trend_bull(const Model &in) {
    const string s = in.calculation.symbol;
    const ENUM_TIMEFRAMES t = in.calculation.timeframe;

    const double e21 = EMA_Indicator::get(s, t, 21);
    const double e50 = EMA_Indicator::get(s, t, 50);
    const double e2h = EMA_Indicator::get(s, t, 200);

    return e21 > e50 && e50 > e2h;
  }

public:
  static void manage_stop(const Model &in) {
    if (is_stop_out_buy(in) == false)
      return;

    Order os[];

    API::receive(os, in.requirement.prefix);

    for (int i = 0; i < ArraySize(os); i++)
      API::remove(os[i]);
  }

  static void manage_trend(const Model &in) {
    if (is_trend_bull(in))
      return;

    Order os[];
    Position ps[];

    API::receive(os, in.requirement.prefix);
    API::receive(ps, in.requirement.prefix);

    for (int i = 0; i < ArraySize(os); i++)
      API::remove(os[i]);
    for (int i = 0; i < ArraySize(ps); i++)
      API::close_buy(ps[i]);
  }
};