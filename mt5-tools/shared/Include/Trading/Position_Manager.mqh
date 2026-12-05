#include <Collection\Array.mqh>
#include <String\String.mqh>
#include <Trading\Strategy_Input.mqh>

class Position_Manager {
protected:
  static bool update(const MqlTradeRequest &in) {
    MqlTradeResult r = {};

    return OrderSend(in, r);
  }

public:
  static void receive(Position &outs[], const string prefix) {
    int c = PositionsTotal();
    ulong t = 0;

    for (int i = 0; i < c; i++) {
      if ((t = PositionGetTicket(i)) <= 0)
        continue;

      Position p = {};

      p.name = PositionGetString(POSITION_COMMENT);
      p.symbol = PositionGetString(POSITION_SYMBOL);
      p.price_exit = PositionGetDouble(POSITION_TP);
      p.price_open = PositionGetDouble(POSITION_PRICE_OPEN);
      p.price_stop = PositionGetDouble(POSITION_SL);
      p.volume = PositionGetDouble(POSITION_VOLUME);
      p.ticket = t;

      if (String::does_contain(p.name, prefix))
        Array::add(outs, p);
    }
  }

  static void sort_by_price_exit_desc(Position &ios[]) {
    int c = ArraySize(ios);

    if (c < 1)
      return;

    for (int i = 1; i < c; i++) {
      for (int j = 0; j < i; j++) {
        if (ios[j].price_exit >= ios[i].price_exit)
          continue;

        Position m = ios[j];
        ios[j] = ios[i];
        ios[i] = m;
      }
    }
  }

  static void sort_by_price_open_desc(Position &ios[]) {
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

  static void update(const Position &in) {
    MqlTradeRequest r = {};

    r.action = TRADE_ACTION_SLTP;
    r.position = in.ticket;
    r.symbol = in.symbol;
    r.sl = in.price_stop;
    r.tp = in.price_exit;

    if (update(r) == false) {
      PrintFormat("Request Error (%d) %s | Exit: %.1f | Volume: %.2f | Symbol: "
                  "%s | Ticket: %d",
                  GetLastError(), in.name, in.price_exit, in.volume, in.symbol,
                  in.ticket);

      return;
    }

    PrintFormat("%-20s | %-20s | %-20s", StringFormat("Updated:  %7s", in.name),
                StringFormat("Exit:     %7.2f", in.price_exit),
                StringFormat("Open:     %7.2f", in.price_open),
                StringFormat("Volume:   %7.2f", in.volume));
  }
};
