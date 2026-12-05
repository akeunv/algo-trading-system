#include <Trading_Panel\Trade_Panel.mqh>

Trade_Panel PANEL;

int OnInit() {
  if (!PANEL.Create(0, "", 0, 20, 20, 350, 260))
    return INIT_FAILED;

  PANEL.Run();

  return INIT_SUCCEEDED;
}

void OnDeinit(const int reason) { PANEL.Destroy(reason); }

void OnChartEvent(const int id, const long &lparam, const double &dparam,
                  const string &sparam) {
  PANEL.ChartEvent(id, lparam, dparam, sparam);
}
