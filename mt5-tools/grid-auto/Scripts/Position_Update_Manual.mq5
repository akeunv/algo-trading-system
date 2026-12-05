#property script_show_inputs

#include <Engine\Initializer.mqh>
#include <Engine\Position_Filter.mqh>
#include <Engine\Position_Filter_Criterion.mqh>
#include <Engine\Position_Updater.mqh>

input group "Distribution" input(
    name = "Distribution High") double in_distribution_high = 4540.0;
input(name = "Distribution Low") double in_distribution_low = 4480.0;

input group "Exits" input(name = "Gap D") double in_gap_d = GRID_GAP_D_DEFAULT;
input(name = "Exit Distance") double in_exit_distance =
    GRID_EXIT_DISTANCE_DEFAULT;

class Script_Position_Updater : Position_Updater {
public:
  using Position_Updater::sort_by_price_open_desc;
  using Position_Updater::update;
};

class Script_Printer : Printer {
public:
  using Printer::print;
};

void OnStart() {
  Position_Model ps[];
  Model m = Model();

  Initializer::initialize(m);
  m.calculation.distribution_high = in_distribution_high;
  m.calculation.distribution_low = in_distribution_low;
  m.calculation.gap_d = in_gap_d;
  m.requirement.exit_distance = in_exit_distance;

  m.api.receive_positions(ps);

  ArrayResize(m.filter.criteria, 2);
  m.filter.criteria[0] = Position_Filter_Criterion::is_name_empty;
  m.filter.criteria[1] =
      Position_Filter_Criterion::is_price_open_below_distribution_low;

  Position_Filter::filter(ps, m);
  Script_Position_Updater::sort_by_price_open_desc(ps);
  Script_Position_Updater::update(ps, m.requirement, m.calculation);

  m.filter.criteria[0] =
      Position_Filter_Criterion::is_price_exit_at_or_above_distribution_low;
  m.filter.criteria[1] =
      Position_Filter_Criterion::is_price_exit_at_or_below_distribution_high;

  Position_Filter::filter(ps, m);

  print(ps);
}

void print(const Position_Model &ins[]) {
  double s = 0.0;

  Print("");

  for (int i = 0; i < ArraySize(ins); i++) {
    Position_Model p = ins[i];
    double f = (p.price_exit - p.price_open) * p.volume;
    if (0 <= f)
      s += f;

    Script_Printer::print(p, i);
  }

  PrintFormat("Profit: %.3f", s);
}
