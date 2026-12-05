#include <Engine\Enum_Update_Mode.mqh>
#include <Model\Candle_Model.mqh>

struct Simulation_Model {
  Candle_Model candle;

  ENUM_TIMEFRAMES timeframe;
  ENUM_UPDATE_MODE update_mode;
  string symbol;
  datetime begin;
  datetime end;
  double balance;
  double exit_distance;
  double unrealized;
  double unrealized_low;
  int interval_ms;
  int position_count_total;
  int position_count_losing;
  int position_count_winning;
};
