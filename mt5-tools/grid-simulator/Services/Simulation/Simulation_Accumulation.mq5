#property service
#property script_show_inputs

#include <Accumulation\Accumulation.mqh>
#include <Engine\Initializer.mqh>
#include <Engine\Null_API.mqh>
#include <Engine\Task_Runner.mqh>

input group "Accumulation" input(name = "Symbol") string in_symbol = "";

void OnStart() {
  Print("======== Accumulation Dry Run =========");

  if (in_symbol == "") {
    Print("Symbol is empty. A service has no chart symbol, so set Symbol.");
    return;
  }

  Model m = Model();

  Initializer::initialize(m);
  Accumulation::configure(m);

  m.calculation.symbol = in_symbol;
  m.market.symbol = in_symbol;

  m.api.send = Null_API::send;
  m.api.update = Null_API::update;

  Task_Runner::run(m);

  PrintFormat("Calculate: %s | Produce: %s | Validate: %s | Send: %s",
              EnumToString(m.task_result.calculate),
              EnumToString(m.task_result.produce),
              EnumToString(m.task_result.validate),
              EnumToString(m.task_result.send));
}
