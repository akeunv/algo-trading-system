#property script_show_inputs

#include <Collection\Array.mqh>

input group "Grid" input(name = "Range High") double in_range_high = 4000.0;
input(name = "Range Low") double in_range_low = 3400.0;
input(name = "Gap A") double in_gap_a = 10.0;
input(name = "Gap D") double in_gap_d = 20.0;
input(name = "Volume") double in_volume = 0.01;

struct Position_Model {
  double price_exit;
  double price_open;
  double profit;
};

void OnStart() {
  Print("======== Profit Calculation =========");

  if (in_gap_a <= 0) {
    Print("Gap A must be greater than zero");
    return;
  }

  Position_Model ps[];

  for (double po = in_range_high, pe = in_range_high + in_gap_d;
       po >= in_range_low; po -= in_gap_a, pe += in_gap_d) {
    Position_Model m = {};

    m.price_open = po;
    m.price_exit = pe;
    m.profit = (pe - po) * in_volume;

    Array::add(ps, m);
  }

  double sum = 0.0;

  for (int i = 0; i < ArraySize(ps); i++) {
    Position_Model m = ps[i];

    PrintFormat("%d | %.1f - %.1f = %.1f", i + 1, m.price_exit, m.price_open,
                m.profit);

    sum += m.profit;
  }

  PrintFormat("Sum: %.1f", sum);
}
