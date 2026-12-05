#include <Model\API_Service_Model.mqh>
#include <Model\API_Service_Result_Model.mqh>
#include <Model\Account_Model.mqh>
#include <Model\Calculation_Model.mqh>
#include <Model\Callback_Model.mqh>
#include <Model\Indication_Model.mqh>
#include <Model\Market_Model.mqh>
#include <Model\Operation_Model.mqh>
#include <Model\Order_Model.mqh>
#include <Model\Position_Model.mqh>
#include <Model\Requirement_Model.mqh>
#include <Model\Task_Result_Model.mqh>
#include <Model\Validation_Model.mqh>

struct Model {
  Account_Model account;
  API_Service_Model api;
  Callback_Model callback;
  Calculation_Model calculation;
  Indication_Model indication;
  Operation_Model operation;
  Order_Model order;
  Market_Model market;
  Requirement_Model requirement;
  Task_Result_Model task_result;
  Validation_Model validation;

  struct Task_Model {
    typedef ENUM_RESULT (*Calculation)(Model &);

    typedef ENUM_RESULT (*Factory)(Order_Model &[], const Model &);

    typedef ENUM_RESULT (*Indication)(Model &);

    typedef ENUM_RESULT (*Print)(const API_Service_Result_Model &[],
                                 const Order_Model &[],
                                 const Validation_Model &[], const Model &);

    typedef ENUM_RESULT (*Send)(API_Service_Result_Model &[],
                                const MqlTradeRequest &[],
                                const API_Service_Model::CB_API_Service_Send);

    typedef ENUM_RESULT (*Transaction_Map)(
        MqlTradeRequest &[], const Order_Model &[],
        const Callback_Model::CB_Transaction_Map);

    typedef ENUM_RESULT (*Update)(Model &);

    typedef ENUM_RESULT (*Validation)(Validation_Model &[], Order_Model &[],
                                      Model &);

    Calculation calculate;
    Indication indicate;
    Factory produce;
    Print print;
    Send send;
    Transaction_Map map;
    Update update;
    Validation validate;

  } task;

  struct Filter_Model {
    typedef bool (*CB_Position_Filter_Criterion)(const Model &,
                                                 const Position_Model &);

    CB_Position_Filter_Criterion criteria[];
  } filter;

  typedef void (*CB_Generic)(Model &);
};
