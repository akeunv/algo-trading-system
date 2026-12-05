#property script_show_inputs

#include <Collection\Array.mqh>
#include <String\String.mqh>

input group "Positions" input(name = "Name Prefix") string in_prefix = "G ";

input group "Exits" input(name = "Base Price") double in_base_price = 4900.0;
input(name = "Step Percent") double in_step_percent = 1.0;

struct Position {
  string name;
  string symbol;
  double price_exit;
  double price_open;
  double volume;
  ulong ticket;
};

void OnStart() {

  Print("======== Position Update ========");

  Position ps[];

  receive(ps, in_prefix);
  sort_by_price_open_desc(ps);
  update(ps);
}

void receive(Position &outs[], const string prefix) {
  int count = PositionsTotal();
  ulong ticket = 0;

  for (int i = 0; i < count; i++) {
    if ((ticket = PositionGetTicket(i)) <= 0)
      continue;

    Position m = {};

    m.name = PositionGetString(POSITION_COMMENT);
    m.symbol = PositionGetString(POSITION_SYMBOL);
    m.price_exit = PositionGetDouble(POSITION_TP);
    m.price_open = PositionGetDouble(POSITION_PRICE_OPEN);
    m.volume = PositionGetDouble(POSITION_VOLUME);
    m.ticket = ticket;

    if (String::does_contain(m.name, prefix))
      Array::add(outs, m);
  }
}

void sort_by_price_open_desc(Position &ios[]) {
  int c = ArraySize(ios);

  if (c < 1)
    return;

  for (int i = 1; i < c; i++) {
    for (int j = 0; j < i; j++) {
      if (ios[j].price_open >= ios[i].price_open)
        continue;

      Position m = ios[j];
      ios[j] = ios[i];
      ios[i] = m;
    }
  }
}

void update(Position &ios[]) {
  double p = in_base_price;
  double r = p * in_step_percent * 0.01;

  for (int i = ArraySize(ios) - 1, j = 1; i >= 0; i--, j++) {
    Position m = ios[i];

    m.price_exit = p + r * j;

    update(m);
  }
}

bool update(const MqlTradeRequest &in) {
  MqlTradeResult result = {};

  if (OrderSend(in, result))
    return true;

  PrintFormat("Request Error (%u %s)", result.retcode, result.comment);

  return false;
}

void update(const Position &in) {
  MqlTradeRequest r = {};

  r.action = TRADE_ACTION_SLTP;
  r.position = in.ticket;
  r.symbol = in.symbol;
  r.sl = 0.0;
  r.tp = in.price_exit;

  if (update(r) == false) {
    PrintFormat(
        "Not updated %s | Exit: %.2f | Volume: %.3f | Symbol: %s | Ticket: %d",
        in.name, in.price_exit, in.volume, in.symbol, in.ticket);

    return;
  }

  PrintFormat("%-20s | %-20s | %-20s | %-20s",
              StringFormat("Updated:  %7s", in.name),
              StringFormat("Exit:     %7.2f", in.price_exit),
              StringFormat("Open:     %7.2f", in.price_open),
              StringFormat("Volume:   %7.3f", in.volume));
}
