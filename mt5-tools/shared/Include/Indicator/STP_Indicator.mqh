#include <Indicator\ATR_Indicator.mqh>
#include <Trading\Strategy_Input.mqh>

class STP_Indicator {
protected:
  static double calculate_stop_bear(const Input_STP &in

  ) {
    double a =
        ATR_Indicator::get(in.symbol, in.timeframe, in.atr_period) * 1.19;
    double h = iHigh(in.symbol, in.timeframe, 1);
    double l = iLow(in.symbol, in.timeframe, 1);
    double m = (h + l) / 2;

    return m + a * in.atr_mult;
  }

  static double calculate_stop_bull(const Input_STP &in

  ) {
    double a =
        ATR_Indicator::get(in.symbol, in.timeframe, in.atr_period) * 1.19;
    double h = iHigh(in.symbol, in.timeframe, 1);
    double l = iLow(in.symbol, in.timeframe, 1);
    double m = (h + l) / 2;

    return m - a * in.atr_mult;
  }

  static bool is_new(const STP &in1, const STP &in2) {
    return in1.symbol != in2.symbol || in1.timeframe != in2.timeframe ||
           in1.timestamp != in2.timestamp;
  }

  static void renew_bear(STP &io, const Input_STP &in) {
    double s = calculate_stop_bear(in);

    if (s < io.trail_stop)
      io.trail_stop = s;

    io.timestamp = iTime(in.symbol, in.timeframe, 0);

    PrintFormat("RENEW | T: %s | D: %s | S: %.2f", (string)io.timestamp,
                EnumToString(io.direction), io.trail_stop);
  }

  static void renew_bull(STP &io, const Input_STP &in) {
    double s = calculate_stop_bull(in);

    if (s > io.trail_stop)
      io.trail_stop = s;

    io.timestamp = iTime(in.symbol, in.timeframe, 0);

    PrintFormat("RENEW | T: %s | D: %s | S: %.2f", (string)io.timestamp,
                EnumToString(io.direction), io.trail_stop);
  }

public:
  static bool is_crossed_dw(const STP &in) {
    double c = iClose(in.symbol, in.timeframe, 1);

    return in.direction == DIRECTION_BULL && c < in.trail_stop;
  }

  static bool is_crossed_up(const STP &in) {
    double c = iClose(in.symbol, in.timeframe, 1);

    return in.direction == DIRECTION_BEAR && c > in.trail_stop;
  }

  static void reset_to_bear(STP &io, const Input_STP &in) {
    io.symbol = in.symbol;
    io.direction = DIRECTION_BEAR;
    io.timeframe = in.timeframe;
    io.timestamp = iTime(in.symbol, in.timeframe, 0);
    io.trail_stop = calculate_stop_bear(in);

    PrintFormat("RESET | T: %s | D: %s | S: %.2f", (string)io.timestamp,
                EnumToString(io.direction), io.trail_stop);
  }

  static void reset_to_bull(STP &io, const Input_STP &in) {
    io.symbol = in.symbol;
    io.direction = DIRECTION_BULL;
    io.timeframe = in.timeframe;
    io.timestamp = iTime(in.symbol, in.timeframe, 0);
    io.trail_stop = calculate_stop_bull(in);

    PrintFormat("RESET | T: %s | D: %s | S: %.2f", (string)io.timestamp,
                EnumToString(io.direction), io.trail_stop);
  }

  static void update(STP &io, const Input_STP &in) {
    STP s = {};

    s.symbol = in.symbol;
    s.timeframe = in.timeframe;
    s.timestamp = iTime(in.symbol, in.timeframe, 0);

    if (is_new(io, s) == false)
      return;

    if (io.direction == DIRECTION_BEAR)
      renew_bear(io, in);
    else if (io.direction == DIRECTION_BULL)
      renew_bull(io, in);
  }
};
