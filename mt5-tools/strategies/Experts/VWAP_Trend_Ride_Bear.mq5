#include <Strategies/VWAP_Trend_Ride.mqh>

input group "RSI Count" input(name = "Risk %") double input_risk = 5.0;
input(name = "Volume") double input_volume = 0.1;
input(name = "Count") int input_count = 10;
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

  run_vrbe();
}

void run_vrbe() {
  Input_VWAP_Ride in = {};

  in.name = "VRBE";
  in.symbol = _Symbol;
  in.volume = input_volume;
  in.timeframe = input_timeframe;
  in.risk = input_risk;
  in.count = input_count;

  VWAP_Trend_Ride::run_bear(CACHE_VWAP, in);
}
