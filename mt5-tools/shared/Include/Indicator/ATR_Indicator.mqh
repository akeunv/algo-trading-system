#include <Indicator\Indicator_Buffer.mqh>

class ATR_Indicator {
public:
  static double get(const string symbol, const ENUM_TIMEFRAMES timeframe,
                    const int period) {
    double out = 0.0;

    Indicator_Buffer::read(iATR(symbol, timeframe, period), 0, 0, out);

    return out;
  }
};
