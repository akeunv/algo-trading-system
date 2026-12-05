#include <Trading\API.mqh>
#include <Trading_Panel\Break_Even.mqh>

input group "Break-even" input(name = "Strategy") string in_name = "BOH";
input(name = "Trigger Ratio") double in_trigger_ratio = 0.5;

input group "Session close" input(name = "Strategy (empty = off)") string
    in_session_name = "";
input(name = "Hour") int in_session_hour = 23;
input(name = "Minute") int in_session_minute = 50;

input group "System" input(name = "Interval Seconds") int in_interval_sec = 1;

int OnInit() {
  EventSetTimer(in_interval_sec);

  return INIT_SUCCEEDED;
}

void OnDeinit(const int reason) { EventKillTimer(); }

void OnTimer() {
  if (in_session_name != "")
    close_session_trades(in_session_name);

  move_stops_to_break_even(in_name);
}

void close_session_trades(const string name) {
  MqlDateTime now = {};
  TimeToStruct(TimeTradeServer(), now);

  if (now.hour != in_session_hour || now.min != in_session_minute)
    return;
  if (API::count_position(name) <= 0)
    return;

  PrintFormat("[%02d:%02d:%02d] Session close for %s", now.hour, now.min,
              now.sec, name);

  API::close_all(name);
}

void move_stops_to_break_even(const string name) {
  Position positions[];
  int count = API::receive(positions, name);

  for (int i = 0; i < count; i++) {
    Position p = positions[i];
    double price = p.type == POSITION_TYPE_BUY
                       ? SymbolInfoDouble(p.symbol, SYMBOL_BID)
                       : SymbolInfoDouble(p.symbol, SYMBOL_ASK);

    if (Break_Even::is_due(p, price, in_trigger_ratio) == false)
      continue;

    p.price_stop = p.price_open;

    API::update(p);
  }
}
