#include <Engine\Enum_Result.mqh>
#include <Model\ATR_Model.mqh>
#include <Model\Candle_Model.mqh>

struct Indication_Model {
  ATR_Model daily_atr_20;
  Candle_Model previous_day_candle;
  ENUM_RESULT trend_candle;
  ENUM_RESULT trend_ma;
};
