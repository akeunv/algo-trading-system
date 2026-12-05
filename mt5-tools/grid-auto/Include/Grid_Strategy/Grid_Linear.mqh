#include <Collection\Array.mqh>
#include <Engine\Calculator.mqh>
#include <Engine\Indicator.mqh>
#include <Engine\Position_Updater.mqh>
#include <Format\Order_Name_Format.mqh>
#include <Grid_Strategy\Grid.mqh>
#include <Model\Model.mqh>
#include <Model\Validation_Model.mqh>

class Grid_Linear : Grid {
private:
  class Grid_Position_Updater : Position_Updater {
  public:
    using Position_Updater::raise_exits;
    using Position_Updater::receive_prefixed_positions;
    using Position_Updater::sort_by_price_open_desc;
    using Position_Updater::update;
  };

  static void calculate_profit(Calculation_Model &calculation,
                               const Indication_Model &indication,
                               const Requirement_Model &requirement) {
    double x = indication.daily_atr_20.o.atr;
    double y = MathAbs(indication.previous_day_candle.o.h -
                       indication.previous_day_candle.o.l);
    double d = y - x;
    double p = y + d;

    PrintFormat("X: %.3f | Y: %.3f | D: %.3f | P: %.3f", x, y, d, p);

    calculation.exit_distance = MathMax(p, requirement.exit_distance);
  }

public:
  static void configure(Model &io) {
    io.callback.is_valid = Grid_Linear::is_valid;
    io.task.indicate = Indicator::indicate;
    io.task.calculate = Grid_Linear::calculate;
    io.task.produce = Grid_Linear::produce;
    io.task.update = Grid_Linear::update;
  }

  static ENUM_RESULT calculate(Model &io) {
    io.calculation.expiry = Calculator::calculate_expiry(io.calculation.expiry);

    calculate_profit(io.calculation, io.indication, io.requirement);

    return SUCCESS;
  }

  static ENUM_RESULT produce(Order_Model &outs[], const Model &in) {
    return Grid::produce(outs, in);
  }

  static ENUM_RESULT update(Model &io) {
    Position_Model ps[];

    Grid_Position_Updater::receive_prefixed_positions(ps, io);

    int c1 = ArraySize(ps);
    int c2 = io.account.position_count;
    io.account.position_count = c1;

    if (c1 == c2)
      return NA;

    Grid_Position_Updater::sort_by_price_open_desc(ps);
    Grid_Position_Updater::raise_exits(ps, io.calculation);
    Grid_Position_Updater::update(ps, io.requirement, io.calculation);

    return API_Service_Updater::update(ps, io.api);
  }

  static bool is_valid(const Validation_Model &in) {
    return in.name == SUCCESS && in.order_existence == SUCCESS &&
           in.position_existence == SUCCESS &&
           in.price_open_with_market == SUCCESS &&
           in.volume_with_max == SUCCESS && in.volume_with_min == SUCCESS;
  }
};
