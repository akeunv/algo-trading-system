#include <Strategies/VWAP_Trend_Ride.mqh>

input group "VRBU" input(name = "Risk %") double input_risk = 0.2;
input(name = "Volume") double input_volume = 0.1;
input(name = "ATR Period") int input_atr_period = 50;
input(name = "Count") int input_count = 2;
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

  run_vrbu();
}

void run_vrbu() {
  Input_VWAP_Ride in = {};

  in.name = "VRBU";
  in.symbol = _Symbol;
  in.volume = input_volume;
  in.timeframe = input_timeframe;
  in.risk = input_risk;
  in.atr_period = input_atr_period;
  in.count = input_count;

  VWAP_Trend_Ride::run_bull(CACHE_VWAP, in);
}
