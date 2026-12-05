#include <Engine\Calculator.mqh>
#include <Grid_Range\Grid_Range_Calculator.mqh>
#include <Model\Model.mqh>

class Ride_Calculator {
private:
  static double get_highest_exit_price(const Position_Model &ins[],
                                       const string prefix) {
    double price = 0.0;

    for (int i = 0; i < ArraySize(ins); i++) {
      if (0 == StringFind(ins[i].name, prefix))
        price = MathMax(price, ins[i].price_exit);
    }

    return price;
  }

protected:
  static double calculate_distribution_low(const Model &in) {
    if (in.api.receive_positions == NULL)
      return in.calculation.distribution_low;

    Position_Model positions[];

    in.api.receive_positions(positions);

    double distribution_low =
        get_highest_exit_price(positions, in.requirement.prefix) +
        in.calculation.gap_d;

    return MathMax(distribution_low, in.calculation.distribution_low);
  }

public:
  static ENUM_RESULT calculate(Model &io) {
    Calculator::calculate(io.calculation);

    io.calculation.accumulation_high =
        iClose(io.calculation.symbol, io.calculation.timeframe, 1);
    io.calculation.accumulation_low =
        iLow(io.calculation.symbol, io.calculation.timeframe, 1);
    io.calculation.distribution_low = calculate_distribution_low(io);

    Grid_Range_Model range = {};

    range.gap = io.calculation.gap_a;
    range.rah = io.calculation.accumulation_high;
    range.ral = io.calculation.accumulation_low;
    range.volume = io.calculation.volume;

    Grid_Range_Calculator::calculate(range);

    io.calculation.count = range.count;
    io.calculation.cost = range.cost;

    return SUCCESS;
  }
};
