#include <Trading\Strategy_Input.mqh>

class Break_Even {
public:
  static double trigger(const Position &in, const double ratio) {
    return in.price_open + (in.price_exit - in.price_open) * ratio;
  }

  static bool is_due(const Position &in, const double price,
                     const double ratio) {
    if (in.price_exit <= 0)
      return false;

    if (in.type == POSITION_TYPE_BUY)
      return in.price_stop < in.price_open && price >= trigger(in, ratio);

    if (in.type == POSITION_TYPE_SELL)
      return (in.price_stop <= 0 || in.price_stop > in.price_open) &&
             price <= trigger(in, ratio);

    return false;
  }
};
