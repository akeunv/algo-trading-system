#property script_show_inputs

#include <Accumulation\Accumulation.mqh>
#include <Engine\Initializer.mqh>

input group "Accumulation" input(name = "Budget") double in_budget = 300.0;
input(name = "Accumulation Gap") double in_gap = 1.0;
input(name = "Accumulation Volume") double in_volume = 0.01;

void OnStart() {
  Print("======== Accumulation Calculation =========");

  ACCUMULATION_TYPE types[] = {CDDG, CDDR, FIXED};

  for (int i = 0; i < ArraySize(types); i++) {
    Model m = Model();

    Initializer::initialize(m);
    Accumulation::configure(m, types[i]);

    m.requirement.cost_max = in_budget;
    m.calculation.budget = in_budget;
    m.calculation.gap_a = in_gap;
    m.calculation.volume = in_volume;

    ENUM_RESULT result = Accumulation::calculate(m);

    PrintFormat("%-5s | %-9s | High: %8.2f | Low: %8.2f | Gap: %5.1f | Count: "
                "%3d | Cost: %8.2f",
                EnumToString(types[i]), EnumToString(result),
                m.calculation.accumulation_high, m.calculation.accumulation_low,
                m.calculation.gap_a, m.calculation.count, m.calculation.cost);
  }
}
