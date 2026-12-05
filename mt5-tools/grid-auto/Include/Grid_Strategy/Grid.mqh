#include <Engine\Calculator.mqh>
#include <Engine\Position_Updater.mqh>
#include <Format\Order_Name_Format.mqh>
#include <Model\Model.mqh>
#include <Model\Validation_Model.mqh>

class Grid {
protected:
  static void map(Order_Model &out, const Calculation_Model &calculation,
                  const string prefix, const double price_exit,
                  const double price_open) {
    out.expiry = calculation.expiry;
    out.symbol = calculation.symbol;
    out.name = Order_Name_Format::form(prefix, price_open);
    out.volume = calculation.volume;
    out.price_exit = NormalizeDouble(price_exit, 3);
    out.price_open = NormalizeDouble(price_open, 3);
  }

  static void map(Order_Model &out, const Calculation_Model &calculation,
                  const string prefix, const double price_exit,
                  const double price_open, const double price_stop) {
    out.expiry = calculation.expiry;
    out.symbol = calculation.symbol;
    out.name = Order_Name_Format::form(prefix, price_open);
    out.volume = calculation.volume;
    out.price_exit = NormalizeDouble(price_exit, 3);
    out.price_open = NormalizeDouble(price_open, 3);
    out.price_stop = NormalizeDouble(price_stop, 3);
  }

public:
  static void configure(Model &io) {
    io.callback.is_valid = Grid::is_valid;
    io.task.indicate = NULL;
    io.task.calculate = Grid::calculate;
    io.task.produce = Grid::produce;
    io.task.update = Position_Updater::update;
  }

  static ENUM_RESULT calculate(Model &io) {
    io.calculation.expiry = Calculator::calculate_expiry(io.calculation.expiry);
    io.calculation.exit_distance = io.requirement.exit_distance;

    return SUCCESS;
  }

  static ENUM_RESULT produce(Order_Model &outs[], const Model &in) {
    ArrayResize(outs, in.calculation.count);
    Market_Model market = in.market;
    in.api.receive_market(market);

    double price = market.price;
    double price_mod = MathMod(price, in.calculation.gap_a);
    double price_open = price - price_mod;
    double price_exit = price_open + in.calculation.exit_distance;

    for (int i = 0; i < in.calculation.count; i++) {
      Order_Model o = {};

      map(o, in.calculation, in.requirement.prefix, price_exit, price_open);

      outs[i] = o;

      price_open -= in.calculation.gap_a;
      price_exit -= in.calculation.gap_d;
    }

    return SUCCESS;
  }

  static bool is_valid(const Validation_Model &in) {
    return in.name == SUCCESS && in.order_existence == SUCCESS &&
           in.position_existence == SUCCESS &&
           in.price_open_with_max == SUCCESS &&
           in.price_open_with_min != FAIL &&
           in.price_open_with_market == SUCCESS &&
           in.volume_with_max == SUCCESS && in.volume_with_min == SUCCESS;
  }
};
