#include <Strategies\Burst.mqh>

input(name = "Size Percent") double input_burst_percent = 0.004;
input(name = "Reward") double input_reward = 2.0;
input(name = "Volume") double input_volume = 0.1;
input(name = "Order Count") int input_count = 2;
input(name = "Interval Seconds") int input_interval_sec = 1;
input(name = "Enable Buy") bool input_is_enabled_buy = true;
input(name = "Enable Sell") bool input_is_enabled_sell = true;
input(name = "Enable Print") bool input_is_enabled_print = true;

datetime TIME_LAST_TRADED_CANDLE;

int OnInit() {
  EventSetTimer(input_interval_sec);

  return (INIT_SUCCEEDED);
}

void OnTimer() { run_burst(); }

void run_burst() {
  Input_Burst i = {};
  Order b = {};
  Order s = {};

  i.burst_percent = input_burst_percent;

  b.type = ORDER_TYPE_BUY;
  b.reward = input_reward;
  b.volume = input_volume;
  b.count = input_count;
  b.name = "BRB";

  s.type = ORDER_TYPE_SELL;
  s.reward = input_reward;
  s.volume = input_volume;
  s.count = input_count;
  s.name = "BRS";

  datetime t = iTime(_Symbol, PERIOD_M15, 1);

  if (input_is_enabled_print == true)
    Burst::print(i);

  if (t == TIME_LAST_TRADED_CANDLE)
    return;

  if (input_is_enabled_buy == true && Burst::is_valid_buy(i, b) == true) {
    Burst::buy(b, TIME_LAST_TRADED_CANDLE);
  }

  if (input_is_enabled_sell == true && Burst::is_valid_sell(i, s) == true) {
    Burst::sell(s, TIME_LAST_TRADED_CANDLE);
  }

  Burst::manage_position_buy(b.name);
  Burst::manage_position_sell(s.name);
}
