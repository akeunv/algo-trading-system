#include <Ride\Ride.mqh>
#include <Test\Test.mqh>

class Ride_Validation_Test {
private:
  static Validation_Model init_model() {
    Validation_Model out = {};

    out.name = SUCCESS;
    out.position_existence = SUCCESS;
    out.price_open_with_market = SUCCESS;
    out.volume_with_max = SUCCESS;

    return out;
  }

protected:
  static Test_Result *test_is_valid_true() {
    return Test::assert(Ride::is_valid(init_model()), true,
                        "test_is_valid_true");
  }

  static Test_Result *test_is_valid_false_existing_position() {
    Validation_Model m = init_model();
    m.position_existence = FAIL;

    return Test::assert(Ride::is_valid(m), false,
                        "test_is_valid_false_existing_position");
  }

  static Test_Result *test_is_valid_false_price_above_market() {
    Validation_Model m = init_model();
    m.price_open_with_market = FAIL;

    return Test::assert(Ride::is_valid(m), false,
                        "test_is_valid_false_price_above_market");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_is_valid_true,
                                     test_is_valid_false_existing_position,
                                     test_is_valid_false_price_above_market};

    return Test::run(tests, Test_Config("Ride Validation Test", detail));
  }
};
