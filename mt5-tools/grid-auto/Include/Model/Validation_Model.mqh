#include <Engine\Enum_Result.mqh>

struct Validation_Model {
  ENUM_RESULT cost;
  ENUM_RESULT name;
  ENUM_RESULT order_existence;
  ENUM_RESULT position_count_max;
  ENUM_RESULT position_existence;
  ENUM_RESULT price_open_with_max;
  ENUM_RESULT price_open_with_min;
  ENUM_RESULT price_open_with_market;
  ENUM_RESULT trend_candle;
  ENUM_RESULT trend_ma;
  ENUM_RESULT volume_with_max;
  ENUM_RESULT volume_with_min;
};
