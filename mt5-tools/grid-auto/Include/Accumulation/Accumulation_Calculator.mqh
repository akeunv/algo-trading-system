#include <Engine\Bollinger_Band_Indicator.mqh>
#include <Engine\Calculator.mqh>
#include <Grid_Sizing\Grid_Sizing_Calculator.mqh>

class Accumulation_Calculator {
protected:
  static Bollinger_Band_Model init_band(const string symbol) {
    Bollinger_Band_Model out = {};

    out.i.timeframe = PERIOD_D1;
    out.i.symbol = symbol;
    out.i.period = 20;
    out.i.deviation = 2.0;
    out.i.shift = 0;

    return out;
  }

  static void calculate_range(Calculation_Model &out,
                              const Bollinger_Band_Model &in) {
    double high = MathFloor(in.o.mid);

    out.accumulation_high = high - MathMod(high, out.gap_a);
    out.accumulation_low = MathFloor(in.o.bot);
  }

public:
  static ENUM_RESULT calculate(Calculation_Model &io) {
    Calculator::calculate(io);

    Bollinger_Band_Model band = init_band(io.symbol);

    if (false == Bollinger_Band_Indicator::indicate(band))
      return FAIL;

    calculate_range(io, band);

    return Grid_Sizing_Calculator::calculate(io);
  }
};
