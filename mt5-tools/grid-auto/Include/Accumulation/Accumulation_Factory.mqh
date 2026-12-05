#include <Format\Order_Name_Format.mqh>
#include <Model\Model.mqh>

class Accumulation_Factory {
public:
  static ENUM_RESULT produce(Order_Model &outs[], const Model &in) {
    ArrayResize(outs, in.calculation.count);

    double price_open = in.calculation.accumulation_high;

    for (int i = 0; i < in.calculation.count; i++) {
      Order_Model o = {};

      o.expiry = in.calculation.expiry;
      o.symbol = in.calculation.symbol;
      o.volume = in.calculation.volume;
      o.name = Order_Name_Format::form(in.requirement.prefix, price_open);
      o.price_open = NormalizeDouble(price_open, 3);
      outs[i] = o;

      price_open -= in.calculation.gap_a;
    }

    return SUCCESS;
  }
};
