#include <Collection\Array.mqh>
#include <Engine\Calculator.mqh>
#include <Engine\Position_Filter.mqh>
#include <Engine\Position_Filter_Criterion.mqh>
#include <Engine\Position_Updater.mqh>
#include <Format\Order_Name_Format.mqh>
#include <Grid_Strategy\Grid.mqh>
#include <Model\Model.mqh>
#include <Model\Validation_Model.mqh>

class Grid_Light : Grid {
public:
  static void configure(Model &io) {
    io.callback.is_valid = Grid_Light::is_valid;
    io.task.indicate = NULL;
    io.task.calculate = Grid_Light::calculate;
    io.task.produce = Grid_Light::produce;
    io.task.update = Position_Updater::update;
  }

  static ENUM_RESULT calculate(Model &io) {
    io.calculation.expiry = Calculator::calculate_expiry(io.calculation.expiry);
    io.calculation.exit_distance = io.requirement.exit_distance;

    return SUCCESS;
  }

  static ENUM_RESULT produce(Order_Model &outs[], const Model &in) {
    return Grid::produce(outs, in);
  }

  static bool is_valid(const Validation_Model &in) {
    return in.name == SUCCESS && in.order_existence == SUCCESS &&
           in.position_existence == SUCCESS &&
           in.price_open_with_market == SUCCESS &&
           in.volume_with_max == SUCCESS && in.volume_with_min == SUCCESS;
  }
};
