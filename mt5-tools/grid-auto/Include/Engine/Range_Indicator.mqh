#include <Format\Currency_Format.mqh>
#include <Model\Range_Model.mqh>

class Range_Indicator {
public:
  static void calculate(Range_Model &io) {
    string sb = _Symbol;
    ENUM_TIMEFRAMES tf = PERIOD_D1;
    // clang-format off
    datetime dt = D'2026-02-27';
    // clang-format on

    int s = iBarShift(sb, tf, dt);

    double b = 5140.0;
    double p = 12.0;

    io.m = b + (s * p);
    io.h = io.m + 260.0;
    io.l = io.m - 370.0;

    io.label =
        StringFormat("%-10s | %-10s | %-10s",
                     StringFormat("H: %5s", Currency_Format::form(io.h, 0)),
                     StringFormat("M: %5s", Currency_Format::form(io.m, 0)),
                     StringFormat("L: %5s", Currency_Format::form(io.l, 0)));
  }
};
