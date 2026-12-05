#include <Engine\Enum_Result.mqh>
#include <Model\Candle_Model.mqh>
#include <Model\Market_Model.mqh>
#include <Model\Order_Model.mqh>
#include <Model\Position_Model.mqh>

struct API_Service_Model {
  typedef bool (*CB_API_Service_Send)(const MqlTradeRequest &);

  typedef void (*CB_Candle_Receive)(Candle_Model &[], const string,
                                    const ENUM_TIMEFRAMES, const int, const int,
                                    const datetime);

  typedef bool (*CB_Indicator_Receive)(double &, const string,
                                       const ENUM_TIMEFRAMES, const int,
                                       const datetime);

  typedef void (*CB_Market_Receive)(Market_Model &);

  typedef void (*CB_Order_Receive)(Order_Model &[]);

  typedef void (*CB_Position_Receive)(Position_Model &[]);

  typedef void (*CB_API_Service_Update)(const Position_Model &);

  CB_Candle_Receive receive_candles;
  CB_Indicator_Receive receive_atr;
  CB_Indicator_Receive receive_ema;
  CB_Market_Receive receive_market;
  CB_Order_Receive receive_orders;
  CB_Position_Receive receive_positions;
  CB_API_Service_Send send;
  CB_API_Service_Update update;

  ENUM_TIMEFRAMES timeframe;
  string symbol;
  datetime at;
  datetime begin;
  datetime end;
};
