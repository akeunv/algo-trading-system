#include <Model\API_Service_Model.mqh>

// Values the history stub returns and the calls it records. Each test calls
// History_Stub::reset first.
Candle_Model history_stub_candles[];
double history_stub_atr;
double history_stub_ema_21;
double history_stub_ema_50;
double history_stub_ema_200;
bool history_stub_atr_ok;
int history_stub_ema_fail_period;
int history_stub_atr_period;
int history_stub_calls;
datetime history_stub_at;
datetime history_stub_atr_at;
datetime history_stub_ema_at;
ENUM_TIMEFRAMES history_stub_timeframe;

class History_Stub {
public:
  static void reset() {
    ArrayFree(history_stub_candles);
    history_stub_atr = 0.0;
    history_stub_ema_21 = 0.0;
    history_stub_ema_50 = 0.0;
    history_stub_ema_200 = 0.0;
    history_stub_atr_ok = true;
    history_stub_ema_fail_period = 0;
    history_stub_atr_period = 0;
    history_stub_calls = 0;
    history_stub_at = 0;
    history_stub_atr_at = 0;
    history_stub_ema_at = 0;
    history_stub_timeframe = PERIOD_CURRENT;
  }

  static void connect(API_Service_Model &io) {
    io.receive_candles = History_Stub::receive;
    io.receive_atr = History_Stub::receive_atr;
    io.receive_ema = History_Stub::receive_ema;
  }

  // Adds the candle that the stub returns for the timeframe and the shift.
  static void add(const ENUM_TIMEFRAMES timeframe, const int shift,
                  const double o, const double h, const double l,
                  const double c, const datetime t = 0) {
    Candle_Model m = {};

    m.i.timeframe = timeframe;
    m.i.shift = shift;
    m.o.o = o;
    m.o.h = h;
    m.o.l = l;
    m.o.c = c;
    m.o.t = t;

    int n = ArraySize(history_stub_candles);

    ArrayResize(history_stub_candles, n + 1);
    history_stub_candles[n] = m;
  }

  // Returns the added candles for the shifts, the oldest first. A shift
  // without a candle is left out, so the caller gets fewer candles.
  static void receive(Candle_Model &outs[], const string symbol,
                      const ENUM_TIMEFRAMES timeframe, const int shift,
                      const int count, const datetime at) {
    history_stub_calls++;
    history_stub_at = at;
    history_stub_timeframe = timeframe;

    ArrayResize(outs, 0);

    for (int s = shift + count - 1; s >= shift; s--) {
      for (int i = 0; i < ArraySize(history_stub_candles); i++) {
        Candle_Model m = history_stub_candles[i];

        if (m.i.timeframe != timeframe || m.i.shift != s)
          continue;

        int n = ArraySize(outs);

        ArrayResize(outs, n + 1);
        outs[n] = m;
      }
    }
  }

  // Fails, with out 0, when history_stub_atr_ok is false.
  static bool receive_atr(double &out, const string symbol,
                          const ENUM_TIMEFRAMES timeframe, const int period,
                          const datetime at) {
    history_stub_calls++;
    history_stub_atr_at = at;
    history_stub_atr_period = period;

    out = history_stub_atr_ok ? history_stub_atr : 0.0;

    return history_stub_atr_ok;
  }

  // Fails, with out 0, for the period history_stub_ema_fail_period.
  static bool receive_ema(double &out, const string symbol,
                          const ENUM_TIMEFRAMES timeframe, const int period,
                          const datetime at) {
    history_stub_calls++;
    history_stub_ema_at = at;
    out = 0.0;

    if (period == history_stub_ema_fail_period)
      return false;

    switch (period) {
    case 21:
      out = history_stub_ema_21;
      break;
    case 50:
      out = history_stub_ema_50;
      break;
    case 200:
      out = history_stub_ema_200;
      break;
    }

    return true;
  }
};
