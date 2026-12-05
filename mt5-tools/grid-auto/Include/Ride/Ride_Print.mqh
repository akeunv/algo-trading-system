#include <Format\Currency_Format.mqh>
#include <Model\Model.mqh>

class Ride_Print {
public:
  static void print(const Order_Model &ins[]) {
    for (int i = 0; i < ArraySize(ins); i++) {
      PrintFormat("%-20s | %-20s | %-20s | %-20s | %-14s | %-20s",
                  StringFormat("Name:     %s", ins[i].name),
                  StringFormat("Open:     %s",
                               Currency_Format::form(ins[i].price_open, 2)),
                  StringFormat("Exit:     %s",
                               Currency_Format::form(ins[i].price_exit, 2)),
                  StringFormat("Distance: %s",
                               Currency_Format::form(
                                   ins[i].price_exit - ins[i].price_open, 2)),
                  StringFormat("Volume:   %.2f", ins[i].volume),
                  StringFormat("Expiry:   %s", TimeToString(ins[i].expiry)));
    }
  }

  static void print(const Calculation_Model &in) {
    PrintFormat(
        "%-14s | %-14s | %-18s | %-20s | %-18s | %-18s | %-18s | %-14s",
        StringFormat("Gap A:    %0.1f", in.gap_a),
        StringFormat("Count:    %s", Currency_Format::form(in.count)),
        StringFormat("Cost:     %s", Currency_Format::form(in.cost, 2)),
        StringFormat("Distance: %s",
                     Currency_Format::form(
                         in.accumulation_high - in.accumulation_low, 2)),
        StringFormat("Acc High: %s",
                     Currency_Format::form(in.accumulation_high, 2)),
        StringFormat("Acc Low:  %s",
                     Currency_Format::form(in.accumulation_low, 2)),
        StringFormat("Dist Low: %s",
                     Currency_Format::form(in.distribution_low, 2)),
        StringFormat("Volume:   %.2f", in.volume));
  }
};
