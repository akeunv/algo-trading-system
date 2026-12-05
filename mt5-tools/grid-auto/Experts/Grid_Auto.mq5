#include <Engine\Initializer.mqh>
#include <Engine\Input.mqh>
#include <Engine\Task_Runner.mqh>
#include <Grid_Strategy\Grid_Substitution.mqh>

input group "System" input(name = "Interval") int input_interval_sec = 1;

Model M = Model();

int OnInit() {
  Initializer::initialize(M);
  Grid_Input::apply(M);

  Grid_Substitution::configure(M);
  M.task.print = NULL;

  EventSetTimer(input_interval_sec);

  return INIT_SUCCEEDED;
}

void OnDeinit(const int reason) { EventKillTimer(); }

void OnTimer() {
  M.api.receive_market(M.market);

  Task_Runner::run(M);
}
