#include <Format\Currency_Format.mqh>
#include <TPO\TPO_Level_Model.mqh>
#include <TPO\TPO_Model.mqh>

class TPO_Print {
private:
  static string get_bar_graph(const int count) {
    string result = "";

    for (int i = 0; i < count; i++)
      result += "+";

    return result;
  }

  static string get_label(const TPO_Level_Model &in1, const TPO_Model &in2) {
    if (is_poc(in1, in2))
      return "POC";
    if (is_vah(in1, in2))
      return "VAH";
    if (is_val(in1, in2))
      return "VAL";

    return "";
  }

  static bool is_poc(const TPO_Level_Model &in1, const TPO_Model &in2) {
    return in1.price == in2.poc;
  }

  static bool is_vah(const TPO_Level_Model &in1, const TPO_Model &in2) {
    return in1.price == in2.vah;
  }

  static bool is_val(const TPO_Level_Model &in1, const TPO_Model &in2) {
    return in1.price == in2.val;
  }

  static void print_graph(const TPO_Level_Model &ins[], const TPO_Model &in) {
    for (int i = 0; i < ArraySize(ins); i++) {
      TPO_Level_Model lm = ins[i];

      PrintFormat("%.0f (%02.0f): %-40s %s", lm.price, lm.frequency,
                  get_bar_graph(lm.frequency), get_label(lm, in));
    }
  }

  static void print_stat(const TPO_Model &in) {
    PrintFormat("AVG: %.2f | AVM: %.2f | POC: %s | VAH: %s | VAL: %s | VAD: %s "
                "| RAH: %s | RAL: %s | RAD: %s",
                in.average_frequency, in.average_multiplier,
                Currency_Format::form(in.poc), Currency_Format::form(in.vah),
                Currency_Format::form(in.val),
                Currency_Format::form(in.vah - in.val),
                Currency_Format::form(in.range_high),
                Currency_Format::form(in.range_low),
                Currency_Format::form(in.range_high - in.range_low));
  }

public:
  static void print(const TPO_Level_Model &ins[], const TPO_Model &in) {
    print_graph(ins, in);
    print_stat(in);
  }
};