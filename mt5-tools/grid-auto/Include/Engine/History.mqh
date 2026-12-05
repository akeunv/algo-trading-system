#include <Model\API_Service_Model.mqh>

// Reads price history through the API at the model's reference time (api.at,
// 0 for now). A read returns false when the API has no reader or the reader
// fails, and a candle read when it returns fewer candles than asked for. The
// terminal reader returns no candles when it does not have one of the bars.
class History {
public:
  static bool read(Candle_Model &outs[], const API_Service_Model &in,
                   const string symbol, const ENUM_TIMEFRAMES timeframe,
                   const int shift, const int count) {
    ArrayResize(outs, 0);

    if (NULL == in.receive_candles)
      return false;

    in.receive_candles(outs, symbol, timeframe, shift, count, in.at);

    return ArraySize(outs) == count;
  }

  static bool read_atr(double &out, const API_Service_Model &in,
                       const string symbol, const ENUM_TIMEFRAMES timeframe,
                       const int period) {
    if (NULL == in.receive_atr)
      return false;

    return in.receive_atr(out, symbol, timeframe, period, in.at);
  }

  static bool read_ema(double &out, const API_Service_Model &in,
                       const string symbol, const ENUM_TIMEFRAMES timeframe,
                       const int period) {
    if (NULL == in.receive_ema)
      return false;

    return in.receive_ema(out, symbol, timeframe, period, in.at);
  }
};
