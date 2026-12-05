#include <Strategies/VWAP_Reversion_Bear.mqh>

input group "VSBE" input(name = "Candle Size") double input_candle_size = 0.15;
input(name = "Distance") double input_distance = 0.6;
input(name = "Risk %") double input_risk = 0.1;
input(name = "Volume") double input_volume = 0.1;
input(name = "Count") int input_count = 1;
input(name = "Timeframe") ENUM_TIMEFRAMES input_timeframe = PERIOD_M5;

input group
    "System" input(name = "Interval Seconds") int input_interval_sec = 1;

VWAP CACHE_VWAP[];

int OnInit() {
  EventSetTimer(input_interval_sec);

  return (INIT_SUCCEEDED);
}

void OnTimer() {
  VWAP_Indicator::update(CACHE_VWAP, _Symbol, input_timeframe);

  run_stbe();
}

void run_stbe() {
  Input_VWAP in = {};

  in.name = "VSBE";
  in.symbol = _Symbol;
  in.volume = input_volume;
  in.timeframe = input_timeframe;
  in.candle_size = input_candle_size;
  in.distance = input_distance;
  in.risk = input_risk;
  in.count = input_count;

  VWAP_Reversion_Bear::run(CACHE_VWAP, in);
}
