#include <Grid_Range\Grid_Range_Calculator.mqh>
#include <Test\Test.mqh>

class Grid_Range_Calculator_Test : Grid_Range_Calculator {
public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_calculate_cost_true,
                                     test_calculate_count_true};

    return Test::run(tests, Test_Config("Grid Range Calculator Test", detail));
  }

  static Test_Result *test_calculate_cost_true() {
    Grid_Range_Model model = {};
    model.gap = 10.0;
    model.count = 5;
    model.volume = 0.1;

    double result = Grid_Range_Calculator::calculate_cost(model);

    return Test::assert(result, 10.0, "test_calculate_cost_true");
  }

  static Test_Result *test_calculate_count_true() {
    Grid_Range_Model model = {};
    model.rah = 4900.0;
    model.ral = 4800.0;
    model.gap = 10;

    int result = Grid_Range_Calculator::calculate_count(model);

    return Test::assert(result, 11, "test_calculate_count_true");
  }
};
