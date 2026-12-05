#include <Grid_Range\Grid_Range_Calculator.mqh>
#include <Grid_Range\Grid_Range_Map.mqh>
#include <Grid_Range\Grid_Range_Print.mqh>

class Grid_Range_Controller {
public:
  static Grid_Range_Model calculate(const Grid_Range_Config &in) {
    Grid_Range_Model out = Grid_Range_Map::from_config(in);

    return Grid_Range_Calculator::calculate(out);
  }

  static Grid_Range_Model calculate(Grid_Range_Model &io) {
    return Grid_Range_Calculator::calculate(io);
  }

  static void print(const Grid_Range_Model &in) { Grid_Range_Print::print(in); }
};
