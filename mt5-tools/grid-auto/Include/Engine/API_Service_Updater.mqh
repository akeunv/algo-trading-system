#include <Model\Model.mqh>
#include <Model\Position_Model.mqh>

class API_Service_Updater {
private:
  static bool update(const MqlTradeRequest &in, MqlTradeResult &out) {
    return OrderSend(in, out);
  }

  static bool is_unchanged(const Position_Model &in) {
    if (!PositionSelectByTicket(in.ticket))
      return false;

    double exit = PositionGetDouble(POSITION_TP);
    double point = SymbolInfoDouble(in.symbol, SYMBOL_POINT);

    return MathAbs(exit - in.price_exit) < point / 2;
  }

public:
  static ENUM_RESULT update(const Position_Model &ins[],
                            const API_Service_Model &api) {
    for (int i = 0; i < ArraySize(ins); i++) {
      Position_Model m = ins[i];

      api.update(m);
    }

    return SUCCESS;
  }

  static void update(const Position_Model &in1) {
    if (is_unchanged(in1))
      return;

    MqlTradeRequest r = {};
    MqlTradeResult result = {};

    r.action = TRADE_ACTION_SLTP;
    r.position = in1.ticket;
    r.symbol = in1.symbol;
    r.sl = 0.0;
    r.tp = in1.price_exit;

    if (update(r, result) == false) {
      PrintFormat("Request Error (%u %s) %s | Exit: %.2f | Volume: %.3f | "
                  "Symbol: %s | Ticket: %d",
                  result.retcode, result.comment, in1.name, in1.price_exit,
                  in1.volume, in1.symbol, in1.ticket);

      return;
    }

    PrintFormat("%-20s | %-20s | %-20s | %-20s",
                StringFormat("Updated:  %7s", in1.name),
                StringFormat("Exit:     %7.2f", in1.price_exit),
                StringFormat("Open:     %7.2f", in1.price_open),
                StringFormat("Volume:   %7.3f", in1.volume));
  }
};
