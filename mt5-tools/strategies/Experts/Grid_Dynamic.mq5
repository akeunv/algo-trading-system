#include <Strategies/Grid_Dynamic.mqh>

input group "Grid" input(name = "Count") int input_count = 30;
input(name = "Enable Bull") bool input_enable_bull = false;
input(name = "Enable Bear") bool input_enable_bear = true;

input group
    "System" input(name = "Interval Seconds") int input_interval_sec = 1;

int OnInit() {
  EventSetTimer(input_interval_sec);

  return (INIT_SUCCEEDED);
}

void OnTimer() {
  if (input_enable_bull)
    run_grid_dynamic_bull();
  if (input_enable_bear)
    run_grid_dynamic_bear();
}

void run_grid_dynamic_bear() {
  Input_Grid_Dynamic in = {};

  in.prefix = "GDBE";
  in.symbol = _Symbol;
  in.timeframe = PERIOD_H4;
  in.volume = 0.1;
  in.count = input_count;

  Grid_Dynamic::run_bear(in);
}

void run_grid_dynamic_bull() {
  Input_Grid_Dynamic in = {};

  in.prefix = "GDBU";
  in.symbol = _Symbol;
  in.timeframe = PERIOD_H4;
  in.volume = 0.1;
  in.count = input_count;

  Grid_Dynamic::run_bull(in);
}
