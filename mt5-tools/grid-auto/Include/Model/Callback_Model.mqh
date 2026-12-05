#include <Model\Order_Model.mqh>
#include <Model\Validation_Model.mqh>

struct Callback_Model {

  typedef ENUM_RESULT (*CB_Calculation)(Calculation_Model &);

  typedef bool (*CB_Validation)(const Validation_Model &);

  typedef void (*CB_Transaction_Map)(MqlTradeRequest &, const Order_Model &);

  CB_Calculation calculate;
  CB_Transaction_Map map;
  CB_Validation is_valid;
};
