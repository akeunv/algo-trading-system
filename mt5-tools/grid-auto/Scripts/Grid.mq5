#property script_show_inputs

#include <Engine\Initializer.mqh>
#include <Engine\Input.mqh>
#include <Engine\Task_Runner.mqh>

input group
    "Limit and update" input(name = "Price Max") double in_price_max = 4350.0;
input(name = "Update Mode") ENUM_UPDATE_MODE in_update_mode = UPDATE_UE;

void OnStart() {
  Model m = Model();

  Initializer::initialize(m);
  Grid_Input::apply(m);

  m.requirement.price_max = in_price_max;
  m.operation.update_mode = in_update_mode;

  Task_Runner::run(m);
}
