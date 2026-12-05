#include <Strategies/Inside_Bar_Bull.mqh>

input group "ISBU" input(name = "Risk %") double in_percent_r = 0.3;
input(name = "Volume") double in_volume = 0.1;
input(name = "Timeframe") ENUM_TIMEFRAMES in_timeframe = PERIOD_M5;

input group
    "System" input(name = "Interval Seconds") int input_interval_sec = 1;

int OnInit() {
  EventSetTimer(input_interval_sec);

  return (INIT_SUCCEEDED);
}

void OnTimer() { run_macl(); }

void run_macl() {
  Input_ISB in = {};

  in.prefix = "ISBU";
  in.symbol = _Symbol;
  in.volume = in_volume;
  in.timeframe = in_timeframe;
  in.percent_r = in_percent_r;

  Inside_Bar_Bull::run(in);
}
