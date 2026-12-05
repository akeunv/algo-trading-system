#include <Engine\GATR_Indicator.mqh>
#include <Engine\History.mqh>
#include <Model\Model.mqh>

class Indicator {
protected:
  static void set_daily_atr_20(Model &io, const Candle_Model &ins[]) {
    io.indication.daily_atr_20.i.timeframe = PERIOD_D1;
    io.indication.daily_atr_20.i.symbol = io.calculation.symbol;
    io.indication.daily_atr_20.i.period = 20;

    GATR_Indicator::calculate(io.indication.daily_atr_20, ins);
  }

  // The previous daily candle is the newest of the candles for the ATR.
  static void set_previous_day_candle(Model &io, const Candle_Model &ins[]) {
    io.indication.previous_day_candle.i.timeframe = PERIOD_D1;
    io.indication.previous_day_candle.i.symbol = io.calculation.symbol;
    io.indication.previous_day_candle.i.shift = 1;

    io.indication.previous_day_candle.o = ins[ArraySize(ins) - 1].o;
  }

public:
  static ENUM_RESULT indicate(Model &io) {
    Candle_Model cs[];

    if (false ==
        History::read(cs, io.api, io.calculation.symbol, PERIOD_D1, 1, 20))
      return FAIL;

    set_daily_atr_20(io, cs);
    set_previous_day_candle(io, cs);

    return SUCCESS;
  }
};
