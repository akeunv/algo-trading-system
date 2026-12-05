#include <Grid_Sizing\Grid_Sizing_Calculator.mqh>
#include <Test\Test.mqh>

class Grid_Sizing_Calculator_Test {
public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_calculate_cddg_cost_true,
                                     test_calculate_cddg_count_true,
                                     test_calculate_cddg_gap_true,
                                     test_calculate_cddg_price_minimum_true,

                                     test_calculate_cddr_cost_true,
                                     test_calculate_cddr_count_true,
                                     test_calculate_cddr_price_minimum_true,

                                     test_calculate_fixed_cost_true,
                                     test_calculate_fixed_count_true,
                                     test_calculate_fixed_price_minimum_true};

    return Test::run(tests, Test_Config("Grid Sizing Calculator Test", detail));
  }

  static Test_Result *test_calculate_cddg_cost_true() {
    Calculation_Model m = {};

    m.budget = 60.0;
    m.gap_a = 10.0;
    m.accumulation_high = 4100.0;
    m.accumulation_low = 4000.0;
    m.volume = 0.1;

    Grid_Sizing_Calculator::calculate_cost_driven_dynamic_gap(m);

    return Test::assert(m.cost, 55.44, "test_calculate_cddg_cost_true");
  }

  static Test_Result *test_calculate_cddg_count_true() {
    Calculation_Model model = {};

    model.budget = 60.0;
    model.gap_a = 10.0;
    model.accumulation_high = 4100.0;
    model.accumulation_low = 4000.0;
    model.volume = 0.1;

    Grid_Sizing_Calculator::calculate_cost_driven_dynamic_gap(model);

    return Test::assert(model.count, 12, "test_calculate_cddg_count_true");
  }

  static Test_Result *test_calculate_cddg_gap_true() {
    Calculation_Model model = {};

    model.budget = 60.0;
    model.gap_a = 10.0;
    model.accumulation_high = 4100.0;
    model.accumulation_low = 4000.0;
    model.volume = 0.1;

    Grid_Sizing_Calculator::calculate_cost_driven_dynamic_gap(model);

    return Test::assert(model.gap_a, 8.4, "test_calculate_cddg_gap_true");
  }

  static Test_Result *test_calculate_cddg_price_minimum_true() {
    Calculation_Model model = {};

    model.budget = 60.0;
    model.gap_a = 10.0;
    model.accumulation_high = 4100.0;
    model.accumulation_low = 4000.0;
    model.volume = 0.1;

    Grid_Sizing_Calculator::calculate_cost_driven_dynamic_gap(model);

    return Test::assert(model.accumulation_low, 4007.6,
                        "test_calculate_cddg_price_minimum_true");
  }

  static Test_Result *test_calculate_cddr_cost_true() {
    Calculation_Model model = {};

    model.budget = 60.0;
    model.gap_a = 10.0;
    model.accumulation_high = 4100.0;
    model.volume = 0.1;

    Grid_Sizing_Calculator::calculate_cost_driven_dynamic_range(model);

    return Test::assert(model.cost, 55.0, "test_calculate_cddr_cost_true");
  }

  static Test_Result *test_calculate_cddr_count_true() {
    Calculation_Model model = {};

    model.budget = 60.0;
    model.gap_a = 10.0;
    model.accumulation_high = 4100.0;
    model.volume = 0.1;

    Grid_Sizing_Calculator::calculate_cost_driven_dynamic_range(model);

    return Test::assert(model.count, 11, "test_calculate_cddr_count_true");
  }

  static Test_Result *test_calculate_cddr_price_minimum_true() {
    Calculation_Model model = {};

    model.budget = 60.0;
    model.gap_a = 10.0;
    model.accumulation_high = 4100.0;
    model.volume = 0.1;

    Grid_Sizing_Calculator::calculate_cost_driven_dynamic_range(model);

    return Test::assert(model.accumulation_low, 4000.0,
                        "test_calculate_cddr_price_minimum_true");
  }

  static Test_Result *test_calculate_fixed_cost_true() {
    Calculation_Model model = {};

    model.gap_a = 10.0;
    model.accumulation_high = 4100.0;
    model.accumulation_low = 4000.0;
    model.volume = 0.1;

    Grid_Sizing_Calculator::calculate_fixed(model);

    return Test::assert(model.cost, 55.0, "test_calculate_fixed_cost_true");
  }

  static Test_Result *test_calculate_fixed_count_true() {
    Calculation_Model model = {};

    model.gap_a = 10.0;
    model.accumulation_high = 4100.0;
    model.accumulation_low = 4000.0;
    model.volume = 0.1;

    Grid_Sizing_Calculator::calculate_fixed(model);

    return Test::assert(model.count, 11, "test_calculate_fixed_count_true");
  }

  static Test_Result *test_calculate_fixed_price_minimum_true() {
    Calculation_Model model = {};

    model.gap_a = 10.0;
    model.accumulation_high = 4100.0;
    model.accumulation_low = 4000.0;
    model.volume = 0.1;

    Grid_Sizing_Calculator::calculate_fixed(model);

    return Test::assert(model.accumulation_low, 4000.0,
                        "test_calculate_fixed_price_minimum_true");
  }
};