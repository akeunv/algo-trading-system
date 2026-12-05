#include <Indicator/RSI_Indicator.mqh>
#include <Strategies/Grid_RSI.mqh>

input group "Grid RSI" input(name = "Count") int input_count = 30;
input(name = "Gap Exit") double input_gap_exit = 2.5;
input(name = "Gap Open") double input_gap_open = 2.5;

input group
    "System" input(name = "Interval Seconds") int input_interval_sec = 1;

ENUM_SIGNAL_RSI SIGNAL_RSI_HQ;
ENUM_SIGNAL_RSI SIGNAL_RSI_H1;
ENUM_SIGNAL_RSI SIGNAL_RSI_H4;

int OnInit() {
  EventSetTimer(input_interval_sec);

  return (INIT_SUCCEEDED);
}

void OnTimer() {
  update_rsi();
  run_grid_dynamic_bear();
  run_grid_dynamic_bull();
}

void run_grid_dynamic_bear() {
  if (SIGNAL_RSI_HQ == RSI_OS || SIGNAL_RSI_H1 == RSI_OS ||
      SIGNAL_RSI_H4 == RSI_OS) {
    PrintFormat("RSI | HQ: %s | H1: %s | H4: %s", EnumToString(SIGNAL_RSI_HQ),
                EnumToString(SIGNAL_RSI_H1), EnumToString(SIGNAL_RSI_H4));

    return;
  }

  Input_Grid in = {};

  in.prefix = "GRBE";
  in.symbol = _Symbol;
  in.timeframe = PERIOD_H4;
  in.gap_e = input_gap_exit;
  in.gap_o = input_gap_open;
  in.volume = 0.1;
  in.count = input_count;

  Grid_RSI::run_bear(in);
}

void run_grid_dynamic_bull() {
  if (SIGNAL_RSI_HQ == RSI_OB || SIGNAL_RSI_H1 == RSI_OB ||
      SIGNAL_RSI_H4 == RSI_OB) {
    PrintFormat("RSI | HQ: %s | H1: %s | H4: %s", EnumToString(SIGNAL_RSI_HQ),
                EnumToString(SIGNAL_RSI_H1), EnumToString(SIGNAL_RSI_H4));

    return;
  }

  Input_Grid in = {};

  in.prefix = "GRBU";
  in.symbol = _Symbol;
  in.timeframe = PERIOD_H4;
  in.gap_e = input_gap_exit;
  in.gap_o = input_gap_open;
  in.volume = 0.1;
  in.count = input_count;

  Grid_RSI::run_bull(in);
}

void update_rsi() {
  double hq = RSI_Indicator::get(_Symbol, PERIOD_M15, 14);
  double h1 = RSI_Indicator::get(_Symbol, PERIOD_H1, 14);
  double h4 = RSI_Indicator::get(_Symbol, PERIOD_H2, 14);

  if (hq >= 70.0)
    SIGNAL_RSI_HQ = RSI_OB;
  else if (hq <= 30.0)
    SIGNAL_RSI_HQ = RSI_OS;
  else if (45 <= hq && hq <= 55.0)
    SIGNAL_RSI_HQ = RSI_MD;

  if (h1 >= 70.0)
    SIGNAL_RSI_H1 = RSI_OB;
  else if (h1 <= 30.0)
    SIGNAL_RSI_H1 = RSI_OS;
  else if (45 <= h1 && h1 <= 55.0)
    SIGNAL_RSI_H1 = RSI_MD;

  if (h4 >= 70.0)
    SIGNAL_RSI_H4 = RSI_OB;
  else if (h4 <= 30.0)
    SIGNAL_RSI_H4 = RSI_OS;
  else if (45 <= h4 && h4 <= 55.0)
    SIGNAL_RSI_H4 = RSI_MD;
}
