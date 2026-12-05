#property script_show_inputs

#include <Engine\GATR_Indicator.mqh>

input(name = "Max Period") int in_max_period = 100;

void OnStart() {
  Print("======== ATR Period Scan =========");

  ENUM_TIMEFRAMES timeframes[] = {PERIOD_D1, PERIOD_W1, PERIOD_MN1};

  for (int i = 0; i < ArraySize(timeframes); i++) {
    ATR_Model m = {};
    m.i.symbol = _Symbol;
    m.i.timeframe = timeframes[i];

    for (int period = 1; period <= in_max_period; period++) {
      m.i.period = period;

      GATR_Indicator::indicate(m);

      PrintFormat("%10s | Period: %03d | ATR: %4.2f",
                  EnumToString(m.i.timeframe), m.i.period, m.o.atr);
    }
  }
}
