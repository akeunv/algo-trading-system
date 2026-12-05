#include <Test\Accumulation\Accumulation_Factory_Test.mqh>
#include <Test\Accumulation\Accumulation_Validation_Test.mqh>
#include <Test\Camarilla\Camarilla_Factory_Test.mqh>
#include <Test\Collection\Array_Test.mqh>
#include <Test\Grid_Range\Grid_Range_Calculator_Test.mqh>
#include <Test\Grid_Sizing\Grid_Sizing_Calculator_Test.mqh>
#include <Test\Indicator\Bollinger_Band\Bollinger_Band_Test.mqh>
#include <Test\Ride\Ride_Calculator_Test.mqh>
#include <Test\Ride\Ride_Factory_Test.mqh>
#include <Test\Ride\Ride_Validation_Test.mqh>
#include <Test\Simulation\Candle_Data_Manager_Test.mqh>
#include <Test\Simulation\Simulation_Data_Manager_Test.mqh>
#include <Test\Strategy\Grid_Angle_Test.mqh>
#include <Test\Strategy\Grid_Test.mqh>
#include <Test\Strategy\Grid_Trend_Test.mqh>
#include <Test\Strategy\Strategy_Configure_Test.mqh>
#include <Test\TPO\TPO_Calculator_Test.mqh>
#include <Test\TPO\TPO_Factory_Test.mqh>
#include <Test\Trading_Panel\Break_Even_Test.mqh>
#include <Test\Transaction\Transaction_Map_Test.mqh>

#include <Test\API_Service_Receiver_Test.mqh>
#include <Test\API_Service_Updater_Test.mqh>
#include <Test\ATR_Indicator_Test.mqh>
#include <Test\Calculator_Test.mqh>
#include <Test\Candle_Indicator_Test.mqh>
#include <Test\Indicator_Test.mqh>
#include <Test\MA_Indicator_Test.mqh>
#include <Test\Position_Filter_Test.mqh>
#include <Test\Position_Updater_Test.mqh>
#include <Test\Simulator_Test.mqh>
#include <Test\Task_Runner_Test.mqh>
#include <Test\Validator_Test.mqh>

void OnStart() {
  Print("======== T E S T ! =========");

  bool detail = true;

  Test_Result *results[] = {Array_Test::run(detail),

                            API_Service_Receiver_Test::run(detail),
                            API_Service_Updater_Test::run(detail),
                            ATR_Indicator_Test::run(detail),
                            Calculator_Test::run(detail),
                            Grid_Test::run(detail),
                            Position_Filter_Test::run(detail),
                            Position_Updater_Test::run(detail),
                            Simulator_Test::run(detail),
                            Task_Runner_Test::run(detail),
                            Validator_Test::run(detail),

                            Candle_Indicator_Test::run(detail),
                            Indicator_Test::run(detail),
                            MA_Indicator_Test::run(detail),

                            Accumulation_Factory_Test::run(detail),
                            Accumulation_Validation_Test::run(detail),
                            Bollinger_Band_Test::run(detail),
                            Break_Even_Test::run(detail),
                            Candle_Data_Manager_Test::run(detail),
                            Simulation_Data_Manager_Test::run(detail),
                            Camarilla_Factory_Test::run(detail),
                            Grid_Angle_Test::run(detail),
                            Grid_Trend_Test::run(detail),
                            Strategy_Configure_Test::run(detail),
                            Grid_Range_Calculator_Test::run(detail),
                            Grid_Sizing_Calculator_Test::run(detail),
                            Ride_Calculator_Test::run(detail),
                            Ride_Factory_Test::run(detail),
                            Ride_Validation_Test::run(detail),
                            TPO_Calculator_Test::run(detail),
                            TPO_Factory_Test::run(detail),
                            Transaction_Map_Test::run(detail)};

  Test::print(results, Test_Config("Total"));
  Test::clean(results);

  PrintFormat("Built %s | Ran %s",
              TimeToString(__DATETIME__, TIME_DATE | TIME_SECONDS),
              TimeToString(TimeLocal(), TIME_DATE | TIME_SECONDS));
}
