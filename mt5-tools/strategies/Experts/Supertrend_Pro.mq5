#include <Strategies/Supertrend_Pro.mqh>

input group "STP" input(name = "ATR Factor") double in_atr_factor = 3.0;
input(name = "Timeframe") ENUM_TIMEFRAMES in_timeframe = PERIOD_H4;

STP CACHE_STP = {};

int OnInit() {
  CACHE_STP.direction = DIRECTION_BULL;

  return (INIT_SUCCEEDED);
}

void OnTick() { run_stp(); }

void run_stp() {
  Input_STP in = {};

  in.name = "STP";
  in.symbol = _Symbol;
  in.volume = 0.1;
  in.timeframe = in_timeframe;
  in.atr_mult = in_atr_factor;

  STP_Indicator::update(CACHE_STP, in);
  Supertrend_Pro::run(CACHE_STP, in);
}
