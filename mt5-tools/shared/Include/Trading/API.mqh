#include <Collection\Array.mqh>
#include <String\String.mqh>
#include <Trading\Strategy_Input.mqh>

class API {
protected:
  static void request(MqlTradeRequest &request) {
    MqlTradeResult r = {};

    if (OrderSend(request, r) == false) {
      PrintFormat("Order send error %d", GetLastError());
      return;
    }

    PrintFormat("Sent request - %s %s | %s | Open: %.1f | Exit: %.1f | Stop: "
                "%.1f | Volume: %.2f",
                EnumToString(request.action), EnumToString(request.type),
                request.comment, request.price, request.tp, request.sl,
                request.volume);
  }

public:
  static int count_order(const string name) {
    int c = 0;
    ulong t = 0;

    for (int i = 0; i < OrdersTotal(); i++) {
      if ((t = OrderGetTicket(i)) <= 0)
        continue;

      string s = OrderGetString(ORDER_COMMENT);

      if (String::does_begin_with(s, name))
        c++;
    }

    return c;
  }

  static int count_position(const string name) {
    int c = 0;
    ulong t = 0;

    for (int i = 0; i < PositionsTotal(); i++) {
      if ((t = PositionGetTicket(i)) <= 0)
        continue;

      string s = PositionGetString(POSITION_COMMENT);

      if (String::does_begin_with(s, name))
        c++;
    }

    return c;
  }

  static int receive(Order &outs[], const string prefix) {
    int c = OrdersTotal();
    ulong t = 0;

    for (int i = 0; i < c; i++) {
      if ((t = OrderGetTicket(i)) <= 0)
        continue;

      Order o = {};

      o.name = OrderGetString(ORDER_COMMENT);
      o.symbol = OrderGetString(ORDER_SYMBOL);
      o.price_exit = OrderGetDouble(ORDER_TP);
      o.price_open = OrderGetDouble(ORDER_PRICE_OPEN);
      o.volume = OrderGetDouble(ORDER_VOLUME_CURRENT);
      o.ticket = t;

      if (String::does_begin_with(o.name, prefix))
        Array::add(outs, o);
    }

    return ArraySize(outs);
  }

  static int receive(Position &outs[], string prefix) {
    int c = PositionsTotal();
    ulong t = 0;

    for (int i = 0; i < c; i++) {
      if ((t = PositionGetTicket(i)) <= 0)
        continue;

      Position p = {};

      p.type = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      p.name = PositionGetString(POSITION_COMMENT);
      p.symbol = PositionGetString(POSITION_SYMBOL);
      p.price_exit = PositionGetDouble(POSITION_TP);
      p.price_open = PositionGetDouble(POSITION_PRICE_OPEN);
      p.price_stop = PositionGetDouble(POSITION_SL);
      p.volume = PositionGetDouble(POSITION_VOLUME);
      p.ticket = t;

      if (String::does_begin_with(p.name, prefix)) {
        Array::add(outs, p);
      }
    }

    return ArraySize(outs);
  }

  static void close_all(const string name) {
    Position ps[];

    receive(ps, name);

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      if (p.type == POSITION_TYPE_BUY) {
        close_buy(p);
        continue;
      }

      if (p.type == POSITION_TYPE_SELL) {
        close_sell(p);
        continue;
      }
    }
  }

  static void close_buy(const Position &in) {

    MqlTradeRequest r = {};

    r.action = TRADE_ACTION_DEAL;
    r.type = ORDER_TYPE_SELL;
    r.type_filling = ORDER_FILLING_IOC;
    r.symbol = in.symbol;
    r.position = in.ticket;
    r.volume = in.volume;
    r.price = SymbolInfoDouble(in.symbol, SYMBOL_BID);

    request(r);
  }

  static void close_buy_all(const string name) {
    Position ps[];

    receive(ps, name);

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      close_buy(p);
    }
  }

  static void close_sell(const Position &in) {

    MqlTradeRequest r = {};

    r.action = TRADE_ACTION_DEAL;
    r.type = ORDER_TYPE_BUY;
    r.type_filling = ORDER_FILLING_IOC;
    r.symbol = in.symbol;
    r.position = in.ticket;
    r.volume = in.volume;
    r.price = SymbolInfoDouble(in.symbol, SYMBOL_ASK);

    request(r);
  }

  static void close_sell_all(const string name) {
    Position ps[];

    receive(ps, name);

    for (int i = 0; i < ArraySize(ps); i++) {
      Position p = ps[i];

      close_sell(p);
    }
  }

  static void remove(const Order &in) {
    MqlTradeRequest r = {};

    r.action = TRADE_ACTION_REMOVE;
    r.order = in.ticket;

    request(r);
  }

  static void remove_all(const string name) {
    Order os[];

    receive(os, name);

    for (int i = 0; i < ArraySize(os); i++) {
      Order o = os[i];

      remove(o);
    }
  }

  static void send_limit_order(const Order &in) {
    MqlTradeRequest r = {};

    r.action = TRADE_ACTION_PENDING;
    r.type_time = ORDER_TIME_SPECIFIED;
    r.type = in.type;
    r.expiration = in.expiry;
    r.symbol = in.symbol;
    r.comment = in.name;
    r.volume = in.volume;
    r.price = NormalizeDouble(in.price_open, 2);
    r.sl = NormalizeDouble(in.price_stop, 2);
    r.tp = NormalizeDouble(in.price_exit, 2);

    request(r);
  }

  static void send_market_order(const Order &in) {
    MqlTradeRequest r = {};

    r.action = TRADE_ACTION_DEAL;
    r.type_filling = ORDER_FILLING_IOC;
    r.type = in.type;
    r.symbol = in.symbol;
    r.volume = in.volume;
    r.comment = in.name;
    r.price = in.price_open;
    r.sl = NormalizeDouble(in.price_stop, 2);
    r.tp = NormalizeDouble(in.price_exit, 2);

    request(r);
  }

  static void send_stop_order(const Order &in) {
    MqlTradeRequest r = {};

    r.action = TRADE_ACTION_PENDING;
    r.type_time = ORDER_TIME_SPECIFIED;
    r.type = in.type;
    r.expiration = in.expiry;
    r.symbol = in.symbol;
    r.comment = in.name;
    r.volume = in.volume;
    r.price = NormalizeDouble(in.price_open, 2);
    r.sl = NormalizeDouble(in.price_stop, 2);
    r.tp = NormalizeDouble(in.price_exit, 2);

    request(r);
  }

  static void update(const Order &in) {
    MqlTradeRequest r = {};

    r.action = TRADE_ACTION_MODIFY;
    r.order = in.ticket;
    r.type_time = ORDER_TIME_SPECIFIED;
    r.type = in.type;
    r.expiration = in.expiry;
    r.symbol = in.symbol;
    r.comment = in.name;
    r.volume = in.volume;
    r.price = NormalizeDouble(in.price_open, 2);
    r.sl = NormalizeDouble(in.price_stop, 2);
    r.tp = NormalizeDouble(in.price_exit, 2);

    request(r);
  }

  static void update(const Position &in) {
    MqlTradeRequest r = {};

    r.action = TRADE_ACTION_SLTP;
    r.position = in.ticket;
    r.symbol = in.symbol;
    r.sl = in.price_stop;
    r.tp = in.price_exit;

    request(r);
  }
};
