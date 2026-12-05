#include <Model\API_Service_Model.mqh>
#include <Model\Market_Model.mqh>
#include <Model\Order_Model.mqh>
#include <Model\Position_Model.mqh>

class Null_API {
public:
  static void receive(Order_Model &outs[]) {}

  static void receive(Position_Model &outs[]) {}

  static void receive(Market_Model &io) {}

  static bool send(const MqlTradeRequest &in) { return true; }

  static void update(const Position_Model &in) {}
};
