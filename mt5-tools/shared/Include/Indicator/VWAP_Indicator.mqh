#include <Collection\Array.mqh>
#include <Trading\Strategy_Input.mqh>

class VWAP_Indicator {
protected:
  static double calculate(const string symbol,
                          const ENUM_TIMEFRAMES timeframe) {
    datetime b = iTime(symbol, PERIOD_D1, 0);
    datetime e = iTime(symbol, timeframe, 0);
    long n = Bars(symbol, timeframe, b, e);

    double cvp = 0.0;
    double cvl = 0.0;

    for (int i = 1; i < n; i++) {
      double h = iHigh(symbol, timeframe, i);
      double l = iLow(symbol, timeframe, i);
      double c = iClose(symbol, timeframe, i);
      double v = (double)iVolume(symbol, timeframe, i);
      double a = (h + l + c) / 3;

      cvp += a * v;
      cvl += v;
    }

    return cvp / cvl;
  }

  static bool is_new(const VWAP &ins[], const VWAP &in) {
    for (int i = 0; i < ArraySize(ins); i++) {
      VWAP v = ins[i];

      if (v.symbol == in.symbol && v.timeframe == in.timeframe &&
          v.timestamp == in.timestamp) {
        return false;
      }
    }

    return true;
  }

  static void renew(VWAP &ios[], VWAP &io) {
    int c = ArraySize(ios);
    io.vwap = calculate(io.symbol, io.timeframe);

    if (c <= 0) {
      Array::add(ios, io);
      return;
    }

    for (int i = 0; i < c; i++) {
      if (ios[i].symbol == io.symbol && ios[i].timeframe == io.timeframe) {
        ios[i].timestamp = io.timestamp;
        ios[i].vwap = io.vwap;

        PrintFormat("RENEW | T: %s | V: %.2f", (string)io.timestamp, io.vwap);
      }
    }
  }

public:
  static double get(const VWAP &ins[], const string symbol,
                    const ENUM_TIMEFRAMES timeframe) {
    for (int i = 0; i < ArraySize(ins); i++) {
      VWAP v = ins[i];

      if (v.symbol == symbol && v.timeframe == timeframe) {
        return v.vwap;
      }
    }

    Print("Indicator not found.");
    ExpertRemove();

    return 0.0;
  }

  static void update(VWAP &ios[], const string symbol,
                     const ENUM_TIMEFRAMES timeframe) {
    VWAP v = {};

    v.symbol = symbol;
    v.timeframe = timeframe;
    v.timestamp = iTime(symbol, timeframe, 0);

    if (is_new(ios, v))
      renew(ios, v);
  }
};
