#include <Indicator\ATR_Indicator.mqh>
#include <Trading\Strategy_Input.mqh>

class Supertrend_Indicator {
protected:
  static void calculate(Supertrend &out, const Input_Supertrend &in

  ) {
    double a = ATR_Indicator::get(in.symbol, in.timeframe, in.atr_period);
    double h = iHigh(in.symbol, in.timeframe, 1);
    double l = iLow(in.symbol, in.timeframe, 1);
    double m = (h + l) / 2;

    out.lower = m - a * in.atr_mult;
    out.upper = m + a * in.atr_mult;

    out.symbol = in.symbol;
    out.timeframe = in.timeframe;
    out.timestamp = iTime(in.symbol, in.timeframe, 0);
  }

  static bool is_new(const Supertrend &in1, const Supertrend &in2) {
    return in1.symbol != in2.symbol || in1.timeframe != in2.timeframe ||
           in1.timestamp != in2.timestamp;
  }

  static void renew(Supertrend &io, const Input_Supertrend &in) {
    Supertrend c = {};

    calculate(c, in);

    if (c.lower > io.lower)
      io.lower = c.lower;
    if (c.upper < io.upper)
      io.upper = c.upper;

    io.symbol = c.symbol;
    io.timeframe = c.timeframe;
    io.timestamp = c.timestamp;

    PrintFormat("RENEW | T: %s | L: %.2f | U: %.2f", (string)io.timestamp,
                io.lower, io.upper);
  }

public:
  static bool is_crossed_dw(const Supertrend &in) {
    double c = iClose(in.symbol, in.timeframe, 1);

    return c < in.lower;
  }

  static bool is_crossed_up(const Supertrend &in) {
    double c = iClose(in.symbol, in.timeframe, 1);

    return c > in.upper;
  }

  static void reset(Supertrend &io, const Input_Supertrend &in) {
    calculate(io, in);

    PrintFormat("RESET | T: %s | L: %.2f | U: %.2f", (string)io.timestamp,
                io.lower, io.upper);
  }

  static void update(Supertrend &io, const Input_Supertrend &in) {
    Supertrend s = {};

    s.symbol = in.symbol;
    s.timeframe = in.timeframe;
    s.timestamp = iTime(in.symbol, in.timeframe, 0);

    if (is_new(io, s))
      renew(io, in);
  }
};
