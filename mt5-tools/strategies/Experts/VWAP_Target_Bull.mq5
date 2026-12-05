#include <Strategies/VWAP_Target_Bull.mqh>

input group "VWBU" input(name = "Candle Size") double input_candle_size = 0.5;
input(name = "Distance") double input_distance = 1.2;
input(name = "Profit %") double input_profit = 8.0;
input(name = "Risk %") double input_risk = 0.8;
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

  run_vwbu();
}

void run_vwbu() {
  Input_VWAP in = {};

  in.name = "VWBU";
  in.symbol = _Symbol;
  in.volume = input_volume;
  in.timeframe = input_timeframe;
  in.candle_size = input_candle_size;
  in.distance = input_distance;
  in.profit = input_profit;
  in.risk = input_risk;
  in.count = input_count;

  VWAP_Target_Bull::run(CACHE_VWAP, in);
}
