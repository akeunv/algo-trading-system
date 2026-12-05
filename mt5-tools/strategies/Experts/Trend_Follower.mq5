#include <Strategies\Trend_Follower.mqh>

input group "TF" input(name = "Timeframe")
    ENUM_TIMEFRAMES input_tf_timeframe = PERIOD_H1;
input(name = "ATR") double input_tf_atr_factor = 2.0;
input(name = "Volume") double input_tf_volume = 0.2;
input(name = "ATR Period") int input_tf_atr_period = 14;
input(name = "Enable_Print") bool input_tf_enable_print = false;

input group
    "System" input(name = "Interval Seconds") int input_interval_sec = 1;

int OnInit() {
  EventSetTimer(input_interval_sec);

  return (INIT_SUCCEEDED);
}

void OnTimer() { run_trend_follower_bull_h1(); }

void run_trend_follower_bull_h1() {
  Input_Trend_Follower in = {};

  in.name = "TFB 1H";
  in.symbol = _Symbol;
  in.timeframe = input_tf_timeframe;
  in.atr_multiplier = input_tf_atr_factor;
  in.atr_period = input_tf_atr_period;
  in.volume = input_tf_volume;

  if (input_tf_enable_print)
    Trend_Follower::print(in);

  Trend_Follower::run_bull(in);
}
