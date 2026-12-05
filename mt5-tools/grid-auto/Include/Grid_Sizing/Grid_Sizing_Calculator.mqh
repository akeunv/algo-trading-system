#include <Engine\Enum_Result.mqh>
#include <Model\Calculation_Model.mqh>

class Grid_Sizing_Calculator {
private:
  static double calculate_cost(const Calculation_Model &in) {
    double cost = 0.0;

    for (int i = 0; i < in.count; i++)
      cost += i * in.gap_a * in.volume;

    return NormalizeDouble(cost, 3);
  }

  static int calculate_count(const Calculation_Model &in) {
    return (int)((in.accumulation_high - in.accumulation_low) / in.gap_a + 1);
  }

  static int calculate_count_by_budget(const Calculation_Model &in) {
    double cost = 0.0;
    int count = 0;

    while (true) {
      double next = cost + count * in.gap_a * in.volume;

      if (in.budget < next)
        return count;

      cost = next;
      count++;
    }
  }

  static double calculate_gap_by_budget(const Calculation_Model &in) {
    double gap = in.gap_a;

    for (Calculation_Model m = in; m.gap_a > 0; m.gap_a -= 0.1) {
      m.count = calculate_count(m);

      if (m.budget < calculate_cost(m))
        return gap;

      gap = NormalizeDouble(m.gap_a, 1);
    }

    return gap;
  }

  static double calculate_price_minimum(const Calculation_Model &in) {
    return in.accumulation_high - in.gap_a * (in.count - 1);
  }

public:
  static ENUM_RESULT calculate_cost_driven_dynamic_gap(Calculation_Model &io) {
    io.gap_a = calculate_gap_by_budget(io);
    io.count = calculate_count(io);
    io.cost = calculate_cost(io);
    io.accumulation_low = calculate_price_minimum(io);

    return SUCCESS;
  }

  static ENUM_RESULT
  calculate_cost_driven_dynamic_range(Calculation_Model &io) {
    io.count = calculate_count_by_budget(io);
    io.cost = calculate_cost(io);
    io.accumulation_low = calculate_price_minimum(io);

    return SUCCESS;
  }

  static ENUM_RESULT calculate_fixed(Calculation_Model &io) {
    io.count = calculate_count(io);
    io.cost = calculate_cost(io);
    io.accumulation_low = calculate_price_minimum(io);

    return SUCCESS;
  }

  static ENUM_RESULT calculate(Calculation_Model &io) {
    switch (io.accumulation_type) {
    case CDDG:
      return calculate_cost_driven_dynamic_gap(io);
    case CDDR:
      return calculate_cost_driven_dynamic_range(io);
    case FIXED:
      return calculate_fixed(io);
    }

    return FAIL;
  }
};
