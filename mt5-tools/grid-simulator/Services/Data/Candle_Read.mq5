#property service
#property script_show_inputs

#include <Simulation\Candle_Data_Manager.mqh>

// clang-format off
input datetime in_month = D'2025-12-01';
// clang-format on
input string in_db_name = "cnd";
input string in_table = "XAU";

void OnStart() {
  MqlDateTime month = {};

  TimeToStruct(in_month, month);

  string prefix = StringFormat("%d.%02d", month.year, month.mon);
  int handle = Candle_Data_Manager::open(in_db_name);

  if (handle == INVALID_HANDLE) {
    Print("Failed to open candle database: ", GetLastError());
    return;
  }

  Candle_Model candles[];

  if (false == Candle_Data_Manager::read(candles, prefix, in_table, handle)) {
    Print("Failed to read candles for ", prefix, ": ", GetLastError());
  }

  for (int i = 0; i < ArraySize(candles); i++) {
    Candle_Data_Manager::print(candles[i], i);
  }

  Candle_Data_Manager::close(handle);
}
