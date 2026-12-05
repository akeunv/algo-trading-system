#include <Engine\Configuration.mqh>
#include <Model\Model.mqh>
#include <Ride\Ride_Calculator.mqh>
#include <Ride\Ride_Factory.mqh>

class Ride {
public:
  static void configure(Model &io) {
    io.requirement.prefix = Defaults::RIDE_PREFIX;
    io.requirement.volume_max = Defaults::RIDE_VOLUME_MAX;

    io.calculation.timeframe = Defaults::RIDE_TIMEFRAME;
    io.calculation.distribution_low = Defaults::RIDE_DISTRIBUTION_LOW;
    io.calculation.gap_a = Defaults::RIDE_GAP_A;
    io.calculation.gap_d = Defaults::RIDE_GAP_D;
    io.calculation.volume = Defaults::RIDE_VOLUME;

    io.callback.is_valid = Ride::is_valid;
    io.task.calculate = Ride::calculate;
    io.task.produce = Ride::produce;
  }

  static ENUM_RESULT calculate(Model &io) {
    return Ride_Calculator::calculate(io);
  }

  static ENUM_RESULT produce(Order_Model &outs[], const Model &in) {
    return Ride_Factory::produce(outs, in);
  }

  static bool is_valid(const Validation_Model &in) {
    return in.name == SUCCESS && in.position_existence == SUCCESS &&
           in.price_open_with_market == SUCCESS &&
           in.volume_with_max == SUCCESS;
  }
};
