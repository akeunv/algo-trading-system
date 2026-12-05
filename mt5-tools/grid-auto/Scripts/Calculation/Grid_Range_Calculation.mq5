#property script_show_inputs

#include <Engine\Configuration.mqh>
#include <Grid_Range\Grid_Range_Controller.mqh>

input group "Range" input(name = "Range High") double in_range_high = 4000.0;
input(name = "Range Low") double in_range_low = 3400.0;

input group
    "Gaps to compare" input(name = "Gap From") double in_gap_from = 10.0;
input(name = "Gap To") double in_gap_to = 3.0;
input(name = "Gap Step") double in_gap_step = 1.0;

input group "Order" input(name = "Volume") double in_volume = 0.01;

void OnStart() {
  Print("======== Grid Range Calculation =========");

  if (in_gap_step <= 0) {
    Print("Gap Step must be greater than zero");
    return;
  }

  for (double g = in_gap_from; in_gap_to <= g; g -= in_gap_step) {
    g = NormalizeDouble(g, 1);
    Grid_Range_Config c = init_config(g);
    Grid_Range_Model m = Grid_Range_Controller::calculate(c);

    Grid_Range_Controller::print(m);
  }
}

Grid_Range_Config init_config(const double gap) {
  Grid_Range_Config out = {};

  out.rah = in_range_high;
  out.ral = in_range_low;
  out.volume = in_volume;
  out.gap = gap;

  return out;
}
