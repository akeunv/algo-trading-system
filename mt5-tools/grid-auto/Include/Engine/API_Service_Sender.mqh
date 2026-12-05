#include <Engine\API_Service_Logger.mqh>
#include <Model\API_Service_Model.mqh>

class API_Service_Sender {
private:
  static void send(API_Service_Result_Model &out, const MqlTradeRequest &in,
                   const API_Service_Model::CB_API_Service_Send cb_send) {
    if (cb_send(in) == false) {
      API_Service_Logger::write_error(out, in);
      return;
    }

    API_Service_Logger::write_success(out, in);
  }

public:
  static bool send(const MqlTradeRequest &in) {
    MqlTradeResult r = {};

    return OrderSend(in, r);
  }

  static ENUM_RESULT
  send(API_Service_Result_Model &outs[], const MqlTradeRequest &ins[],
       const API_Service_Model::CB_API_Service_Send cb_send) {
    int c = ArrayResize(outs, ArraySize(ins));

    for (int i = 0; i < c; i++)
      send(outs[i], ins[i], cb_send);

    return SUCCESS;
  }
};
