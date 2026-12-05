#include <Indicator\Indicator_Buffer.mqh>

class EMA_Indicator {
public:
  static double get(const string symbol, const ENUM_TIMEFRAMES timeframe,
                    const int period, int shift = 1) {
    double out = 0.0;

    int handle = iMA(symbol, timeframe, period, shift, MODE_EMA, PRICE_CLOSE);

    Indicator_Buffer::read(handle, 0, 0, out);

    return out;
  }
};
