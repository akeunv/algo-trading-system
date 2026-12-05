#include <Format\Order_Name_Format.mqh>
#include <Model\Model.mqh>

class Ride_Factory {
public:
  static ENUM_RESULT produce(Order_Model &outs[], const Model &in) {
    ArrayResize(outs, in.calculation.count);

    double price_open = in.calculation.accumulation_high;
    double price_exit = in.calculation.distribution_low;

    for (int i = 0; i < in.calculation.count; i++) {
      Order_Model o = {};

      o.name = Order_Name_Format::form(in.requirement.prefix, price_open);
      o.symbol = in.calculation.symbol;
      o.expiry = in.calculation.expiry;
      o.volume = in.calculation.volume;
      o.price_open = NormalizeDouble(price_open, 3);
      o.price_exit = price_exit;
      outs[i] = o;

      price_open -= in.calculation.gap_a;
      price_exit += in.calculation.gap_d;
    }

    return SUCCESS;
  }
};
