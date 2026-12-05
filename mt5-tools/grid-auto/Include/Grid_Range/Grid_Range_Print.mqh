#include <Format\Currency_Format.mqh>
#include <Grid_Range\Grid_Range_Model.mqh>

class Grid_Range_Print {
public:
  static void print(const Grid_Range_Model &in) {
    PrintFormat(
        "%-10s | %-10s | %-20s | %-20s | %-20s | %-20s | %-10s",
        StringFormat("Gap:      %0.1f", in.gap),
        StringFormat("Count:    %5s", Currency_Format::form(in.count)),
        StringFormat("Cost:     %8s", Currency_Format::form(in.cost, 2)),
        StringFormat("Distance: %s", Currency_Format::form(in.rah - in.ral, 2)),
        StringFormat("RAH:      %s", Currency_Format::form(in.rah, 2)),
        StringFormat("RAL:      %s", Currency_Format::form(in.ral, 2)),
        StringFormat("Volume:   %.2f", in.volume));
  }
};
