#include <Model\Candle_Model.mqh>

class Candle_Indicator {
public:
  static void indicate(Candle_Model &io) {
    int mn =
        NULL == io.i.at ? 0 : iBarShift(io.i.symbol, io.i.timeframe, io.i.at);
    int sf = io.i.shift + mn;

    io.o.c = iClose(io.i.symbol, io.i.timeframe, sf);
    io.o.h = iHigh(io.i.symbol, io.i.timeframe, sf);
    io.o.l = iLow(io.i.symbol, io.i.timeframe, sf);
    io.o.o = iOpen(io.i.symbol, io.i.timeframe, sf);
    io.o.t = iTime(io.i.symbol, io.i.timeframe, sf);
  }
};
