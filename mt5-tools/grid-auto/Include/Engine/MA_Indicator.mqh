#include <Indicator\Indicator_Buffer.mqh>
#include <Model\MA_Model.mqh>

class MA_Indicator {
protected:
  static double read(const MA_Model &in, const ENUM_MA_METHOD method) {
    int mn =
        in.i.at == NULL ? 0 : iBarShift(in.i.symbol, in.i.timeframe, in.i.at);
    int sf = in.i.shift + mn;

    int handle =
        iMA(in.i.symbol, in.i.timeframe, in.i.period, sf, method, PRICE_CLOSE);

    double out = 0.0;

    Indicator_Buffer::read(handle, 0, 0, out);

    return out;
  }

  static void set_sma(MA_Model &io) { io.o.sma = read(io, MODE_SMA); }

  static void set_ema(MA_Model &io) { io.o.ema = read(io, MODE_EMA); }

public:
  static void indicate(MA_Model &io) {
    set_sma(io);
    set_ema(io);
  }
};
