#include <Format\Currency_Format.mqh>
#include <Model\Model.mqh>

class Printer {
protected:
  static ENUM_RESULT print(const API_Service_Result_Model &in,
                           const int index) {
    PrintFormat("%-10s | %-200s", StringFormat("%04d", index), in.message);

    return SUCCESS;
  }

  static ENUM_RESULT print(const Order_Model &in, const int index) {
    double distance = in.price_exit <= 0 ? 0 : in.price_exit - in.price_open;
    double profit = distance * in.volume;

    PrintFormat(
        "%-10s | %-20s | %-20s | %-20s | %-20s | %-20s | %-20s | %-20s | %-20s",
        StringFormat("%04d", index), in.name,
        StringFormat("Open:     %8s", Currency_Format::form(in.price_open, 2)),
        StringFormat("Exit:     %8s", Currency_Format::form(in.price_exit, 2)),
        StringFormat("Distance: %8s", Currency_Format::form(distance, 2)),
        StringFormat("Volume:   %7.2f", in.volume),
        StringFormat("Profit:   %8s", Currency_Format::form(profit, 2)),
        StringFormat("Expiry:   %7s", (string)in.expiry),
        StringFormat("Valid:    %7s", String::to_string(in.valid)));

    return SUCCESS;
  }

  static void print(const Position_Model &in, const int index) {
    double distance = in.price_exit <= 0 ? 0 : in.price_exit - in.price_open;
    double profit = distance * in.volume;

    PrintFormat(
        "%-10s | %-20s | %-20s | %-20s | %-20s | %-20s | %-20s",
        StringFormat("%04d", index), in.name,
        StringFormat("Open:     %8s", Currency_Format::form(in.price_open, 2)),
        StringFormat("Exit:     %8s", Currency_Format::form(in.price_exit, 2)),
        StringFormat("Distance: %8s", Currency_Format::form(distance, 2)),
        StringFormat("Volume:   %7.2f", in.volume),
        StringFormat("Profit:   %8s", Currency_Format::form(profit, 2)));
  }

  static ENUM_RESULT print(const Task_Result_Model &in) {
    PrintFormat("%-10s | %-20s | %-20s | %-20s | %-20s | %-20s | %-20s | %-20s",
                StringFormat("%4s", ""),
                StringFormat("IND:      %7s", EnumToString(in.indicate)),
                StringFormat("CAL:      %7s", EnumToString(in.calculate)),
                StringFormat("PRD:      %7s", EnumToString(in.produce)),
                StringFormat("VAL:      %7s", EnumToString(in.validate)),
                StringFormat("MAP:      %7s", EnumToString(in.map)),
                StringFormat("SND:      %7s", EnumToString(in.send)),
                StringFormat("UPD:      %7s", EnumToString(in.update)));

    return SUCCESS;
  }

  static ENUM_RESULT print(const Validation_Model &in, const int index) {
    PrintFormat(
        "%-10s | %-20s | %-20s | %-20s | %-20s | %-20s | %-20s | %-20s",
        StringFormat("%04d", index),
        StringFormat("Name:     %7s", EnumToString(in.name)),
        StringFormat("OE:       %7s", EnumToString(in.order_existence)),
        StringFormat("PE:       %7s", EnumToString(in.position_existence)),
        StringFormat("PC:       %7s", EnumToString(in.position_count_max)),
        StringFormat("PO:       %7s", EnumToString(in.price_open_with_max)),
        StringFormat("TC:       %7s", EnumToString(in.trend_candle)),
        StringFormat("TM:       %7s", EnumToString(in.trend_ma)),
        StringFormat("VL:       %7s", EnumToString(in.volume_with_max)));

    return SUCCESS;
  }

  static void print_input(const Model &in) {
    PrintFormat(
        "%-10s | %-20s | %-20s | %-20s | %-20s", StringFormat("%4s", ""),
        StringFormat("PC MAX:   %8s",
                     Currency_Format::form(in.requirement.price_max, 2)),
        StringFormat("Exit D:   %8s",
                     Currency_Format::form(in.requirement.exit_distance, 2)),
        StringFormat("Gap A:    %8s",
                     Currency_Format::form(in.calculation.gap_a, 2)),
        StringFormat("Gap D:    %8s",
                     Currency_Format::form(in.calculation.gap_d, 2)));
  }

  static void print_separator() {
    string s = "";

    for (int i = 0; i < 200; i++)
      s += "=";

    Print(s);
  }

  static void print_time(const Model &in) {
    Market_Model market = in.market;
    in.api.receive_market(market);

    PrintFormat(
        "%-24s  %-24s       | %-20s",
        StringFormat("[C] %s", (string)TimeCurrent()),
        StringFormat("[L] %s", (string)TimeLocal()),
        StringFormat("MRK:      %8s", Currency_Format::form(market.price, 2)));
  }

public:
  static ENUM_RESULT print(const API_Service_Result_Model &ins1[],
                           const Order_Model &ins2[],
                           const Validation_Model &ins3[], const Model &in) {
    print_separator();
    print_time(in);
    print_input(in);
    print(in.task_result);

    for (int i = 0; i < ArraySize(ins1); i++)
      print(ins1[i], i);

    Print("");

    // A round that stops before validate has orders without validations.
    for (int i = 0; i < ArraySize(ins2); i++) {
      print(ins2[i], i);

      if (i < ArraySize(ins3))
        print(ins3[i], i);

      Print("");
    }

    return SUCCESS;
  }
};
