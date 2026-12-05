#include <Collection\Array.mqh>
#include <Engine\Calculator.mqh>
#include <Engine\Indicator.mqh>
#include <Engine\Position_Filter.mqh>
#include <Engine\Position_Filter_Criterion.mqh>
#include <Engine\Position_Updater.mqh>
#include <Format\Order_Name_Format.mqh>
#include <Grid_Strategy\Grid.mqh>
#include <Model\Model.mqh>
#include <Model\Validation_Model.mqh>

class Grid_Angle : Grid {
protected:
  static double to_degree(double y, double x) {
    double r = atan2(y, x);

    return to_degree(r);
  }

  static double to_degree(double radian) { return (radian * 180) / M_PI; }

  static double calculate_gap_d(double m, double y, double x) {
    double d = to_degree(y, x);
    double n = m - x;
    double p = n / 90.0;
    double r = (d * p) + x;

    return r * 0.1;
  }

  static void calculate_gap_d(Calculation_Model &calculation,
                              const Indication_Model &indication) {
    double cx = indication.daily_atr_20.o.acr;
    double cy =
        indication.previous_day_candle.o.c - indication.previous_day_candle.o.o;
    double gm = cx * 2;

    calculation.gap_d = calculate_gap_d(gm, cy, cx);
  }

public:
  static void configure(Model &io) {
    io.callback.is_valid = Grid_Angle::is_valid;
    io.task.indicate = Indicator::indicate;
    io.task.calculate = Grid_Angle::calculate;
    io.task.produce = Grid_Angle::produce;
    io.task.update = Position_Updater::update;
  }

  static ENUM_RESULT calculate(Model &io) {
    io.calculation.expiry = Calculator::calculate_expiry(io.calculation.expiry);
    io.calculation.exit_distance = io.requirement.exit_distance;

    calculate_gap_d(io.calculation, io.indication);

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
