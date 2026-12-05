struct Order_Model {
  string name;
  string symbol;
  datetime expiry;
  double price_exit;
  double price_open;
  double price_stop;
  double volume;
  ulong ticket;
  bool valid;
};
