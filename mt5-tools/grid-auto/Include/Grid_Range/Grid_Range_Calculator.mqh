#include <Grid_Range\Grid_Range_Model.mqh>

class Grid_Range_Calculator {
protected:
  static double calculate_cost(const Grid_Range_Model &in) {
    double cost = 0.0;

    for (int i = 0; i < in.count; i++)
      cost += i * in.gap * in.volume;

    return cost;
  }

  static int calculate_count(const Grid_Range_Model &in) {
    double high = in.rah;
    double low = in.ral;
    double distance = high - low;

    return (int)(distance / in.gap + 1);
  }

public:
  static Grid_Range_Model calculate(Grid_Range_Model &io) {
    io.count = calculate_count(io);
    io.cost = calculate_cost(io);

    return io;
  }
};
