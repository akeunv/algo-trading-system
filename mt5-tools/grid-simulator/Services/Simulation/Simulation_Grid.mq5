#property service
#property script_show_inputs

#include <Collection\Array.mqh>
#include <Engine\Initializer.mqh>
#include <Grid_Strategy\Grid.mqh>
#include <Grid_Strategy\Grid_Angle.mqh>
#include <Grid_Strategy\Grid_Light.mqh>
#include <Grid_Strategy\Grid_Linear.mqh>
#include <Grid_Strategy\Grid_Substitution.mqh>
#include <Simulation\Candle_Data_Manager.mqh>
#include <Simulation\Simulation_Data_Manager.mqh>
#include <Simulation\Simulator.mqh>

enum ENUM_GRID_STRATEGY {
  GRID_BASIC,
  GRID_ANGLE,
  GRID_LIGHT,
  GRID_LINEAR,
  GRID_SUBSTITUTION
};

input group "Strategy" input(name = "Strategy")
    ENUM_GRID_STRATEGY in_strategy = GRID_SUBSTITUTION;

// clang-format off
input group "Period" input(name = "Begin") datetime in_begin = D'2025-12-01';
// clang-format on
// clang-format off
input(name = "End") datetime in_end = D'2025-12-31 23:59';
// clang-format on

input group "Grid" input(name = "Count") int in_count = 20;
input(name = "Volume") double in_volume = 0.01;
input(name = "Update Mode") ENUM_UPDATE_MODE in_update_mode = UPDATE_UE;
input(name = "Price Min (0 = off)") double in_price_min = 0.0;
input(name = "Price Max (0 = off)") double in_price_max = 0.0;

input group "Run" input(name = "Pause per Candle (ms)") int in_pause_ms = 1;

input group "Parameter ranges (from:to:step)" input(
    name = "Gap A") string in_gap_a = "6";
input(name = "Gap D") string in_gap_d = "1:10";
input(name = "Exit Distance") string in_exit_distance = "10:200";

input group
    "Databases" input(name = "Candle Database") string in_candle_db = "cnd";
input(name = "Candle Table") string in_candle_table = "XAU";
input(name = "Result Database") string in_result_db = "gs";
input(name = "Result Table") string in_result_table = "Simulation";

class Grid_Simulator : Simulator {
public:
  using Simulator::print;
  using Simulator::simulate;
};

void OnStart() {
  double gap_as[];
  double gap_ds[];
  double exit_distances[];

  if (false == parse_range(gap_as, in_gap_a) ||
      false == parse_range(gap_ds, in_gap_d) ||
      false == parse_range(exit_distances, in_exit_distance)) {
    Print("Invalid parameter range; use from[:to[:step]]");
    return;
  }

  Candle_Model candles[];

  if (false == read_candles(candles))
    return;

  int handle = Simulation_Data_Manager::open(in_result_db);

  if (handle == INVALID_HANDLE ||
      false == Simulation_Data_Manager::create(in_result_table, handle)) {
    Print("Failed to prepare result database: ", GetLastError());
    Simulation_Data_Manager::close(handle, false);
    return;
  }

  Model models[];
  Simulation_Model simulations[];

  for (int a = 0; a < ArraySize(gap_as); a++)
    for (int d = 0; d < ArraySize(gap_ds); d++)
      for (int p = 0; p < ArraySize(exit_distances); p++) {
        Model m = Model();
        Simulation_Model s = {};

        prepare(m, s, gap_as[a], gap_ds[d], exit_distances[p]);

        Grid_Simulator::simulate(m, s, candles);

        Array::add(models, m);
        Array::add(simulations, s);

        if (false ==
            Simulation_Data_Manager::write(m, s, in_result_table, handle)) {
          Simulation_Data_Manager::close(handle, false);
          return;
        }
      }

  Simulation_Data_Manager::close(handle);

  Print("======== Result ========");

  for (int i = 0; i < ArraySize(models); i++) {
    Grid_Simulator::print(models[i], simulations[i]);
  }
}

void prepare(Model &io1, Simulation_Model &io2, const double gap_a,
             const double gap_d, const double exit_distance) {
  Initializer::initialize(io1, io2);

  switch (in_strategy) {
  case GRID_BASIC:
    Grid::configure(io1);
    break;

  case GRID_ANGLE:
    Grid_Angle::configure(io1);
    break;

  case GRID_LIGHT:
    Grid_Light::configure(io1);
    break;

  case GRID_LINEAR:
    Grid_Linear::configure(io1);
    break;

  case GRID_SUBSTITUTION:
    Grid_Substitution::configure(io1);
    break;
  }

  io1.calculation.count = in_count;
  io1.calculation.volume = in_volume;
  io1.calculation.gap_a = gap_a;
  io1.calculation.gap_d = gap_d;
  io1.operation.update_mode = in_update_mode;
  io1.requirement.price_min = in_price_min;
  io1.requirement.price_max = in_price_max;
  io1.requirement.exit_distance = exit_distance;

  io2.begin = in_begin;
  io2.end = in_end;
  io2.exit_distance = exit_distance;
  io2.interval_ms = in_pause_ms;
  io2.update_mode = in_update_mode;
}

bool read_candles(Candle_Model &outs[]) {
  int handle = Candle_Data_Manager::open(in_candle_db);

  if (handle == INVALID_HANDLE) {
    Print("Failed to open candle database: ", GetLastError());
    return false;
  }

  MqlDateTime month = {};
  MqlDateTime last = {};

  TimeToStruct(in_begin, month);
  TimeToStruct(in_end, last);

  while (month.year * 12 + month.mon <= last.year * 12 + last.mon) {
    string prefix = StringFormat("%d.%02d", month.year, month.mon);

    if (false ==
        Candle_Data_Manager::read(outs, prefix, in_candle_table, handle)) {
      Print("Failed to read candles for ", prefix, ": ", GetLastError());
      return Candle_Data_Manager::close(handle, false);
    }

    month.mon++;

    if (month.mon > 12) {
      month.mon = 1;
      month.year++;
    }
  }

  return Candle_Data_Manager::close(handle);
}

bool parse_range(double &outs[], const string text) {
  string parts[];
  int count = StringSplit(text, ':', parts);

  if (count < 1 || count > 3)
    return false;

  double from = StringToDouble(parts[0]);
  double to = count > 1 ? StringToDouble(parts[1]) : from;
  double step = count > 2 ? StringToDouble(parts[2]) : 1.0;

  if (step <= 0.0 || to < from)
    return false;

  int size = (int)MathFloor((to - from) / step + 1e-9) + 1;

  ArrayResize(outs, size);

  for (int i = 0; i < size; i++) {
    outs[i] = from + i * step;
  }

  return true;
}
