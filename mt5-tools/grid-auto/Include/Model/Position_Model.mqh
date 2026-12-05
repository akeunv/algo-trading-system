struct Position_Model {
  typedef void (*CB)(Position_Model &);

  string name;
  string symbol;
  double price_exit;
  double price_open;
  double price_stop;
  double volume;
  ulong ticket;
};
