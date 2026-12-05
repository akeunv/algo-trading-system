#include <Engine\Candle_Indicator.mqh>
#include <Model\ATR_Model.mqh>

class GATR_Indicator {
protected:
  static void produce(Candle_Model &outs[], const ATR_Model &in) {
    string sb = in.i.symbol;
    ENUM_TIMEFRAMES tf = in.i.timeframe;
    datetime dt = in.i.at;
    // clang-format off
    datetime cp = D'2000-01-01';
    // clang-format on

    int mn = (int)dt < (int)cp ? 0 : iBarShift(sb, tf, dt);
    int mx = in.i.period + mn;
    int ct = in.i.period;

    ArrayResize(outs, ct);

    for (int i = 0, s = mx; i < ct; i++, s--) {
      Candle_Model m = {};
      m.i.symbol = sb;
      m.i.timeframe = tf;
      m.i.shift = s;

      Candle_Indicator::indicate(m);

      outs[i] = m;
    }
  }

public:
  static void calculate(ATR_Model &io, const Candle_Model &ins[]) {
    int c = ArraySize(ins);
    double sc = 0.0;
    double st = 0.0;

    for (int i = 0; i < c; i++) {
      Candle_Model cm = ins[i];
      sc += MathAbs(cm.o.c - cm.o.o);
      st += MathAbs(cm.o.h - cm.o.l);
    }

    io.o.acr = NormalizeDouble(sc / c, 3);
    io.o.atr = NormalizeDouble(st / c, 3);
  }

  static void indicate(ATR_Model &io) {
    Candle_Model cs[];
    produce(cs, io);
    calculate(io, cs);
  }
};
