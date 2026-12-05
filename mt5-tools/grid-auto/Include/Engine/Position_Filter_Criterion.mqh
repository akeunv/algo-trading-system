#include <Model\Model.mqh>
#include <String\String.mqh>

class Position_Filter_Criterion {
public:
  static bool is_in_profit(const Model &in1, const Position_Model &in2) {
    return in2.price_open < in1.market.price;
  }

  static bool is_name_empty(const Model &in1, const Position_Model &in2

  ) {
    return String::is_null_or_empty(in2.name);
  }

  static bool is_prefix(const Model &in1, const Position_Model &in2

  ) {
    return String::does_contain(in2.name, in1.requirement.prefix);
  }

  static bool is_price_exit_at_or_above_distribution_low(
      const Model &in1, const Position_Model &in2

  ) {
    return in2.price_exit >= in1.calculation.distribution_low;
  }

  static bool is_price_exit_at_or_below_distribution_high(
      const Model &in1, const Position_Model &in2

  ) {
    return in2.price_exit <= in1.calculation.distribution_high;
  }

  static bool is_price_open_below_distribution_low(const Model &in1,
                                                   const Position_Model &in2

  ) {
    return in2.price_open < in1.calculation.distribution_low;
  }

  static bool is_profitable(const Model &in1, const Position_Model &in2) {
    double p = in2.price_exit - in1.market.price;

    return p >= in1.requirement.exit_distance;
  }
};
