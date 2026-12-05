#include <Engine\Initializer.mqh>
#include <Engine\Position_Updater.mqh>
#include <Engine\Printer.mqh>
#include <Format\Currency_Format.mqh>

class Script_Position_Updater : Position_Updater {
public:
  using Position_Updater::sort_by_price_open_desc;
};

class Script_Printer : Printer {
public:
  using Printer::print;
};

void OnStart() {
  Position_Model ps[];
  Model m = Model();

  Initializer::initialize(m);

  m.api.receive_positions(ps);

  Script_Position_Updater::sort_by_price_open_desc(ps);

  double s = 0.0;
  int c = ArraySize(ps);

  if (c == 0) {
    PrintFormat("%-20s",
                StringFormat("Count:    %9s", Currency_Format::form(c, 3)));
    return;
  }

  for (int i = 0; i < ArraySize(ps); i++) {
    Position_Model m = ps[i];

    s += m.price_open;

    Script_Printer::print(m, i);
  }

  PrintFormat("%-20s | %-20s",
              StringFormat("Count:    %9s", Currency_Format::form(c, 3)),
              StringFormat("AC:       %9s", Currency_Format::form(s / c, 3)));
}
