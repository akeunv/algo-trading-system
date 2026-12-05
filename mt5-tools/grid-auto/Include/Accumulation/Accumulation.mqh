#include <Accumulation\Accumulation_Calculator.mqh>
#include <Accumulation\Accumulation_Factory.mqh>
#include <Engine\Configuration.mqh>
#include <Model\Model.mqh>

class Accumulation {
public:
  static void configure(Model &io) {
    configure(io, Defaults::ACCUMULATION_SIZING);
  }

  static void configure(Model &io, const ACCUMULATION_TYPE type) {
    io.requirement.prefix = Defaults::ACCUMULATION_PREFIX;
    io.requirement.cost_max = Defaults::ACCUMULATION_BUDGET;
    io.requirement.volume_max = Defaults::ACCUMULATION_VOLUME_MAX;

    io.calculation.accumulation_type = type;
    io.calculation.budget = Defaults::ACCUMULATION_BUDGET;
    io.calculation.gap_a = Defaults::ACCUMULATION_GAP;
    io.calculation.volume = Defaults::ACCUMULATION_VOLUME;

    io.callback.is_valid = Accumulation::is_valid;
    io.task.calculate = Accumulation::calculate;
    io.task.produce = Accumulation::produce;
  }

  static ENUM_RESULT calculate(Model &io) {
    return Accumulation_Calculator::calculate(io.calculation);
  }

  static ENUM_RESULT produce(Order_Model &outs[], const Model &in) {
    return Accumulation_Factory::produce(outs, in);
  }

  static bool is_valid(const Validation_Model &in) {
    return in.cost == SUCCESS && in.name == SUCCESS &&
           in.order_existence == SUCCESS && in.position_existence == SUCCESS &&
           in.price_open_with_market == SUCCESS &&
           in.volume_with_max == SUCCESS;
  }
};
