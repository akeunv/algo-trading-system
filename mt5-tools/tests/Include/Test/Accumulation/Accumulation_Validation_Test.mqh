#include <Accumulation\Accumulation.mqh>
#include <Test\Test.mqh>

class Accumulation_Validation_Test {
private:
  static Validation_Model init_model() {
    Validation_Model out = {};

    out.cost = SUCCESS;
    out.name = SUCCESS;
    out.order_existence = SUCCESS;
    out.position_existence = SUCCESS;
    out.price_open_with_market = SUCCESS;
    out.volume_with_max = SUCCESS;
    out.volume_with_min = UNDEFINED;

    return out;
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_is_valid_true,
                                     test_is_valid_false_cost,
                                     test_is_valid_false_name,
                                     test_is_valid_false_order_existence,
                                     test_is_valid_false_price_open_with_market,
                                     test_is_valid_false_volume_with_max};

    return Test::run(tests,
                     Test_Config("Accumulation Validation Test", detail));
  }

  static Test_Result *test_is_valid_true() {
    return Test::assert(Accumulation::is_valid(init_model()), true,
                        "test_is_valid_true");
  }

  static Test_Result *test_is_valid_false_cost() {
    Validation_Model m = init_model();
    m.cost = FAIL;

    return Test::assert(Accumulation::is_valid(m), false,
                        "test_is_valid_false_cost");
  }

  static Test_Result *test_is_valid_false_name() {
    Validation_Model m = init_model();
    m.name = FAIL;

    return Test::assert(Accumulation::is_valid(m), false,
                        "test_is_valid_false_name");
  }

  static Test_Result *test_is_valid_false_order_existence() {
    Validation_Model m = init_model();
    m.order_existence = FAIL;

    return Test::assert(Accumulation::is_valid(m), false,
                        "test_is_valid_false_order_existence");
  }

  static Test_Result *test_is_valid_false_price_open_with_market() {
    Validation_Model m = init_model();
    m.price_open_with_market = FAIL;

    return Test::assert(Accumulation::is_valid(m), false,
                        "test_is_valid_false_price_open_with_market");
  }

  static Test_Result *test_is_valid_false_volume_with_max() {
    Validation_Model m = init_model();
    m.volume_with_max = FAIL;

    return Test::assert(Accumulation::is_valid(m), false,
                        "test_is_valid_false_volume_with_max");
  }
};
