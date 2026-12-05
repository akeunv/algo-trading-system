#include <Engine\Configuration.mqh>
#include <Model\Model.mqh>

input group
    "Grid" input(name = "Count") int input_grid_count = GRID_COUNT_DEFAULT;
input(name = "Gap A") double input_grid_gap_a = GRID_GAP_A_DEFAULT;
input(name = "Gap D") double input_grid_gap_d = GRID_GAP_D_DEFAULT;
input(name = "Price Min") double input_grid_price_min = GRID_PRICE_MIN_DEFAULT;
input(name = "Exit Distance") double input_grid_exit_distance =
    GRID_EXIT_DISTANCE_DEFAULT;

class Grid_Input {
public:
  static void apply(Model &io) {
    io.calculation.count = input_grid_count;
    io.calculation.gap_a = input_grid_gap_a;
    io.calculation.gap_d = input_grid_gap_d;
    io.requirement.price_min = input_grid_price_min;
    io.requirement.exit_distance = input_grid_exit_distance;
  }
};
