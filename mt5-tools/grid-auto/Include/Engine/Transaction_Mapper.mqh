#include <Collection\Array.mqh>
#include <Model\Model.mqh>

class Transaction_Mapper {
public:
  static ENUM_RESULT map(MqlTradeRequest &outs[], const Order_Model &ins[],
                         Callback_Model::CB_Transaction_Map map) {
    for (int i = 0; i < ArraySize(ins); i++) {
      MqlTradeRequest r = {};
      Order_Model m = ins[i];

      if (m.valid == false)
        continue;

      map(r, m);
      Array::add(outs, r);
    }

    return SUCCESS;
  }
};
