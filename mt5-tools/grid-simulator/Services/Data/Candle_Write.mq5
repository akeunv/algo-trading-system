#property service
#property script_show_inputs

#include <Engine\API_Service_Receiver.mqh>
#include <Simulation\Candle_Data_Manager.mqh>

input group "Source" input string in_symbol = "XAUUSD";
input ENUM_TIMEFRAMES in_timeframe = PERIOD_M1;
// clang-format off
input datetime in_begin = D'2025-12-01';
// clang-format on
// clang-format off
input datetime in_end = D'2025-12-31 23:59';
// clang-format on

input group "Destination" input string in_db_name = "cnd";
input string in_table = "XAU";

void OnStart() {
  Candle_Model candles[];
  API_Service_Model source = {};

  source.symbol = in_symbol;
  source.timeframe = in_timeframe;
  source.begin = in_begin;
  source.end = in_end;

  API_Service_Receiver::receive(candles, source);
  Candle_Data_Manager::filter(candles, source.begin);

  int handle = Candle_Data_Manager::open(
      in_db_name, DATABASE_OPEN_CREATE | DATABASE_OPEN_READWRITE);

  if (handle == INVALID_HANDLE) {
    Print("Failed to open candle database: ", GetLastError());
    return;
  }

  if (false == Candle_Data_Manager::create(in_table, handle)) {
    Print("Failed to create candle table: ", GetLastError());
    Candle_Data_Manager::close(handle, false);
    return;
  }

  for (int i = 0; i < ArraySize(candles); i++) {
    if (false == Candle_Data_Manager::write(candles[i], in_table, handle)) {
      Print("Failed to write candle ", i, ": ", GetLastError());
      break;
    }

    Candle_Data_Manager::print(candles[i], i);
  }

  Candle_Data_Manager::close(handle);
}
