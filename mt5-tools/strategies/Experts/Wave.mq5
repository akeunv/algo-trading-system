#include <Strategies/Wave.mqh>

input group "Wave" input(name = "Count") int input_count = 5;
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
    run_wave_bull_h4();
  if (input_enable_bear)
    run_wave_bear_h4();
}

void run_wave_bear_h4() {
  Input_Wave in = {};

  in.name = "WVBEH4";
  in.symbol = _Symbol;
  in.timeframe = PERIOD_H4;
  in.atr_mlt = 2.0;
  in.volume = 0.1;
  in.count = input_count;

  Wave::run_bear(in);
}

void run_wave_bull_h4() {
  Input_Wave in = {};

  in.name = "WVBUH4";
  in.symbol = _Symbol;
  in.timeframe = PERIOD_H4;
  in.atr_mlt = 2.0;
  in.volume = 0.1;
  in.count = input_count;

  Wave::run_bull(in);
}