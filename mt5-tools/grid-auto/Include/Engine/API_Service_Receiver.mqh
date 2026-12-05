#include <Collection\Array.mqh>
#include <Indicator\Indicator_Buffer.mqh>
#include <Model\API_Service_Model.mqh>
#include <Model\Candle_Model.mqh>
#include <Model\Market_Model.mqh>
#include <Model\Order_Model.mqh>
#include <Model\Position_Model.mqh>

class API_Service_Receiver {
protected:
  static void receive(Candle_Model &out, const API_Service_Model &in,
                      const int shift) {
    out.o.c = iClose(in.symbol, in.timeframe, shift);
    out.o.h = iHigh(in.symbol, in.timeframe, shift);
    out.o.l = iLow(in.symbol, in.timeframe, shift);
    out.o.o = iOpen(in.symbol, in.timeframe, shift);
    out.o.t = iTime(in.symbol, in.timeframe, shift);
  }

  // The shift of the bar at the reference time, 0 when the time is 0 (now)
  // and -1 when the terminal has no bar for the time.
  static int shift_at(const string symbol, const ENUM_TIMEFRAMES timeframe,
                      const datetime at) {
    return NULL == at ? 0 : iBarShift(symbol, timeframe, at);
  }

  // Returns false, with out 0, when there is no bar at the reference time or
  // the indicator has no value for it (no buffer value, or EMPTY_VALUE).
  static bool read(double &out, const int handle, const string symbol,
                   const ENUM_TIMEFRAMES timeframe, const datetime at) {
    int s = shift_at(symbol, timeframe, at);

    out = 0.0;

    if (s < 0)
      return false;

    if (Indicator_Buffer::read(handle, 0, s, out) && out != EMPTY_VALUE)
      return true;

    out = 0.0;

    return false;
  }

public:
  // Returns count candles, the oldest first. The newest candle is shift bars
  // before the bar at the reference time. Returns no candles when the
  // terminal has no bar at the reference time or for one of the candles.
  static void receive(Candle_Model &outs[], const string symbol,
                      const ENUM_TIMEFRAMES timeframe, const int shift,
                      const int count, const datetime at) {
    int sa = shift_at(symbol, timeframe, at);
    int mn = sa + shift;

    ArrayResize(outs, 0);

    if (sa < 0)
      return;

    ArrayResize(outs, count);

    for (int i = 0, s = mn + count - 1; i < count; i++, s--) {
      Candle_Model c = {};

      c.o.c = iClose(symbol, timeframe, s);
      c.o.h = iHigh(symbol, timeframe, s);
      c.o.l = iLow(symbol, timeframe, s);
      c.o.o = iOpen(symbol, timeframe, s);
      c.o.t = iTime(symbol, timeframe, s);

      if (0 == c.o.t) {
        ArrayResize(outs, 0);
        return;
      }

      outs[i] = c;
    }
  }

  static bool receive_atr(double &out, const string symbol,
                          const ENUM_TIMEFRAMES timeframe, const int period,
                          const datetime at) {
    return read(out, iATR(symbol, timeframe, period), symbol, timeframe, at);
  }

  static bool receive_ema(double &out, const string symbol,
                          const ENUM_TIMEFRAMES timeframe, const int period,
                          const datetime at) {
    int handle = iMA(symbol, timeframe, period, 1, MODE_EMA, PRICE_CLOSE);

    return read(out, handle, symbol, timeframe, at);
  }

  static void receive(Candle_Model &outs[], const API_Service_Model &in) {
    int mx = iBarShift(in.symbol, in.timeframe, in.begin);
    int mn = in.end == NULL ? 0 : iBarShift(in.symbol, in.timeframe, in.end);
    int ct = mx - mn + 1;

    ArrayResize(outs, ct);

    for (int i = 0, s = mx; i < ct; i++, s--) {
      Candle_Model c = {};

      receive(c, in, s);

      outs[i] = c;
    }
  }

  static void receive(Order_Model &outs[]) {
    int count = OrdersTotal();
    ulong ticket = 0;

    for (int i = 0; i < count; i++) {
      if ((ticket = OrderGetTicket(i)) <= 0)
        continue;

      Order_Model m = {};

      m.name = OrderGetString(ORDER_COMMENT);
      m.symbol = OrderGetString(ORDER_SYMBOL);
      m.price_exit = OrderGetDouble(ORDER_TP);
      m.price_open = OrderGetDouble(ORDER_PRICE_OPEN);
      m.price_stop = OrderGetDouble(ORDER_SL);
      m.volume = OrderGetDouble(ORDER_VOLUME_CURRENT);
      m.ticket = ticket;

      Array::add(outs, m);
    }
  }

  static void receive(Position_Model &outs[]) {
    int count = PositionsTotal();
    ulong ticket = 0;

    for (int i = 0; i < count; i++) {
      if ((ticket = PositionGetTicket(i)) <= 0)
        continue;

      Position_Model m = {};

      m.name = PositionGetString(POSITION_COMMENT);
      m.symbol = PositionGetString(POSITION_SYMBOL);
      m.price_exit = PositionGetDouble(POSITION_TP);
      m.price_open = PositionGetDouble(POSITION_PRICE_OPEN);
      m.price_stop = PositionGetDouble(POSITION_SL);
      m.volume = PositionGetDouble(POSITION_VOLUME);
      m.ticket = ticket;

      Array::add(outs, m);
    }
  }

  static void receive(Market_Model &io) {
    io.price = SymbolInfoDouble(io.symbol, SYMBOL_ASK);
  }
};
