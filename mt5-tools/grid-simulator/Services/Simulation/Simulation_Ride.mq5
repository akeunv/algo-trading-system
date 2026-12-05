#property service
#property script_show_inputs

#include <Engine\Initializer.mqh>
#include <Ride\Ride.mqh>
#include <Ride\Ride_Print.mqh>

input group "Ride" input(name = "Symbol") string in_symbol = "";
input(name = "Distribution Low") double in_distribution_low = 4900.0;
input(name = "Timeframe") ENUM_TIMEFRAMES in_timeframe = PERIOD_D1;
input(name = "Ride Gap A") double in_gap_a = 1.0;
input(name = "Ride Gap D") double in_gap_d = 10.0;
input(name = "Ride Volume") double in_volume = 0.01;

void OnStart() {
  Print("======== Ride Dry Run =========");

  if (in_symbol == "") {
    Print("Symbol is empty. A service has no chart symbol, so set Symbol.");
    return;
  }

  Model m = Model();
  Order_Model orders[];

  Initializer::initialize(m);
  Ride::configure(m);

  m.calculation.symbol = in_symbol;
  m.calculation.distribution_low = in_distribution_low;
  m.calculation.timeframe = in_timeframe;
  m.calculation.gap_a = in_gap_a;
  m.calculation.gap_d = in_gap_d;
  m.calculation.volume = in_volume;

  Ride::calculate(m);
  Ride::produce(orders, m);

  Ride_Print::print(orders);
  Ride_Print::print(m.calculation);
}
