#include <Indicator\Indicator_Buffer.mqh>

class RSI_Indicator {
private:
  static bool read(const string symbol, const ENUM_TIMEFRAMES timeframe,
                   const int period, double &out) {
    return Indicator_Buffer::read(iRSI(symbol, timeframe, period, PRICE_CLOSE),
                                  0, 0, out);
  }

public:
  static double get(const string symbol, const ENUM_TIMEFRAMES timeframe,
                    const int period) {
    double out = 0.0;

    read(symbol, timeframe, period, out);

    return out;
  }

  static bool is_overbuy(const string symbol, const ENUM_TIMEFRAMES timeframe,
                         const int period) {
    double rsi = 0.0;

    return read(symbol, timeframe, period, rsi) == false || rsi >= 70.0;
  }

  static bool is_oversell(const string symbol, const ENUM_TIMEFRAMES timeframe,
                          const int period) {
    double rsi = 0.0;

    return read(symbol, timeframe, period, rsi) == false || rsi <= 30.0;
  }
};
