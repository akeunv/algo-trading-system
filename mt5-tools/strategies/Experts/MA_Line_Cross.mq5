#include <Strategies/MA_Line_Cross.mqh>

input group "MACL" input(name = "Volume") double in_volume = 0.1;
input(name = "Fast MA Length") int in_ma_fast_length = 9;
input(name = "Slow MA Length") int in_ma_slow_length = 18;
input(name = "Timeframe") ENUM_TIMEFRAMES in_timeframe = PERIOD_H1;

input group
    "System" input(name = "Interval Seconds") int input_interval_sec = 1;

int OnInit() {
  EventSetTimer(input_interval_sec);

  return (INIT_SUCCEEDED);
}

void OnTimer() { run_macl(); }

void run_macl() {
  Input_MACL in = {};

  in.name = "MACL";
  in.symbol = _Symbol;
  in.volume = in_volume;
  in.timeframe = in_timeframe;
  in.ma_fast_length = in_ma_fast_length;
  in.ma_slow_length = in_ma_slow_length;

  MA_Line_Cross::run(in);
}
