#property script_show_inputs

#include <Engine\Initializer.mqh>
#include <Engine\Position_Filter.mqh>
#include <Engine\Position_Filter_Criterion.mqh>
#include <Grid_Strategy\Grid_Linear.mqh>

input group "Positions" input(
    name = "Minimum Exit Distance") double in_min_exit_distance = 180.0;

class Script_Printer : Printer {
public:
  using Printer::print;
};

class Script_Position_Updater : Position_Updater {
public:
  using Position_Updater::raise_exits;
  using Position_Updater::sort_by_price_open_desc;

  static void print(Position_Model &io) {
    Script_Printer::print(io, (int)io.ticket);
  }
};

void OnStart() {

  Print("======== Position Update ========");

  Position_Model ps[];
  Model m = Model();

  Initializer::initialize(m);

  m.api.receive_positions(ps);

  m.calculation.exit_distance = in_min_exit_distance;

  ArrayResize(m.filter.criteria, 1);

  m.filter.criteria[0] = Position_Filter_Criterion::is_prefix;

  Position_Filter::filter(ps, m);
  Script_Position_Updater::sort_by_price_open_desc(ps);
  Script_Position_Updater::raise_exits(ps, m.calculation,
                                       Script_Position_Updater::print);

  API_Service_Updater::update(ps, m.api);
}
