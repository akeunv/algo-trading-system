class VLA_Indicator {
public:
  static double get(const string symbol, const ENUM_TIMEFRAMES timeframe,
                    const int period) {
    double s = 0.0;

    for (int i = 1; i < period; i++) {
      double v = (double)iVolume(symbol, timeframe, i);

      s += v;
    }

    return s / period;
  }
};
