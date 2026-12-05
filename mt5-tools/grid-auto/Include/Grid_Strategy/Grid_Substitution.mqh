#include <Collection\Array.mqh>
#include <Engine\Calculator.mqh>
#include <Engine\Position_Updater.mqh>
#include <Format\Order_Name_Format.mqh>
#include <Grid_Strategy\Grid.mqh>
#include <Model\Model.mqh>
#include <Model\Validation_Model.mqh>

class Grid_Substitution : Grid {
private:
  class Grid_Position_Updater : Position_Updater {
  public:
    using Position_Updater::receive_prefixed_positions;
    using Position_Updater::sort_by_price_open_desc;

    static void update(Position_Model &ios[],
                       const Calculation_Model &calculation) {
      Position_Model ps[];

      double min = get_min_price_exit(ios);
      double p = min;

      if (min <= 0)
        return;

      for (int i = 0; i < ArraySize(ios); i++) {
        Position_Model m = ios[i];

        double d = p - m.price_open;

        if (d < calculation.gap_a) {
          m.price_exit = 0.0;
        } else {
          m.price_exit = p;
          p += calculation.gap_d;
        }

        Array::add(ps, m);
      }

      Array::copy(ios, ps);
    }
  };

public:
  static void configure(Model &io) {
    io.callback.is_valid = Grid_Substitution::is_valid;
    io.task.indicate = NULL;
    io.task.calculate = Grid_Substitution::calculate;
    io.task.produce = Grid_Substitution::produce;
    io.task.update = Grid_Substitution::update;
  }

  static ENUM_RESULT calculate(Model &io) {
    io.calculation.expiry = Calculator::calculate_expiry(io.calculation.expiry);
    io.calculation.exit_distance = io.requirement.exit_distance;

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
    Grid_Position_Updater::update(ps, io.calculation);

    return API_Service_Updater::update(ps, io.api);
  }

  static bool is_valid(const Validation_Model &in) {
    return in.name == SUCCESS && in.order_existence == SUCCESS &&
           in.position_existence == SUCCESS &&
           in.price_open_with_market == SUCCESS &&
           in.price_open_with_min != FAIL && in.volume_with_max == SUCCESS &&
           in.volume_with_min == SUCCESS;
  }
};
