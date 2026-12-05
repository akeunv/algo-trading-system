#include <Accumulation\Accumulation_Type.mqh>
#include <Trading\Enum_Type_Order.mqh>

struct Calculation_Model {
  ENUM_TIMEFRAMES timeframe;
  ACCUMULATION_TYPE accumulation_type;
  ENUM_TYPE_ORDER order_type;
  string symbol;
  datetime expiry;
  double accumulation_high;
  double accumulation_low;
  double budget;
  double cost;
  double distribution_high;
  double distribution_low;
  double gap_a;
  double gap_d;
  double exit_distance;
  double volume;
  int count;
  int shift;
};
