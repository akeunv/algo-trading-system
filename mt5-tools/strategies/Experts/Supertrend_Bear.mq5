#include <Strategies/Supertrend_Bear.mqh>

input group "STBE" input(name = "Timeframe")
    ENUM_TIMEFRAMES input_timeframe = PERIOD_H4;
input(name = "ATR Multiplier") double input_atr_mult = 3.0;
input(name = "Volume") double input_volume = 0.1;
input(name = "ATR Period") int input_atr_period = 10;

input group
    "System" input(name = "Interval Seconds") int input_interval_sec = 1;

Supertrend CACHE_ST;

int OnInit() {
  EventSetTimer(input_interval_sec);

  return (INIT_SUCCEEDED);
}

void OnTimer() { run_stbe(); }

void run_stbe() {
  Input_Supertrend in = {};

  in.name = "STBE";
  in.symbol = _Symbol;
  in.volume = input_volume;
  in.timeframe = input_timeframe;
  in.atr_mult = input_atr_mult;
  in.atr_period = input_atr_period;

  Supertrend_Indicator::update(CACHE_ST, in);

  Supertrend_Bear::run(CACHE_ST, in);
}
