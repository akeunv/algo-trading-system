#property script_show_inputs

#include <Engine\Initializer.mqh>
#include <Engine\Task_Runner.mqh>
#include <Grid_Strategy\Camarilla.mqh>

input group "Update" input(name = "Update Mode")
    ENUM_UPDATE_MODE in_update_mode = UPDATE_UE;
input(name = "Gap D") double in_gap_d = GRID_GAP_D_DEFAULT;
input(name = "Exit Distance") double in_exit_distance =
    GRID_EXIT_DISTANCE_DEFAULT;

void OnStart() {
  Model m = Model();

  Initializer::initialize(m);

  m.operation.update_mode = in_update_mode;
  m.calculation.gap_d = in_gap_d;
  m.requirement.exit_distance = in_exit_distance;

  Camarilla::configure(m);

  m.api.receive_market(m.market);

  Task_Runner::run(m);
}
