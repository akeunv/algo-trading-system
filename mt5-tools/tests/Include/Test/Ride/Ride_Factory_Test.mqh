#include <Ride\Ride_Factory.mqh>
#include <Test\Test.mqh>

class Ride_Factory_Test {
private:
  static Model init_model() {
    Model out = Model();

    out.requirement.prefix = "RD";
    out.calculation.accumulation_high = 4500.0;
    out.calculation.distribution_low = 4900.0;
    out.calculation.gap_a = 1.0;
    out.calculation.gap_d = 10.0;
    out.calculation.count = 100;

    return out;
  }

protected:
  static Test_Result *test_produce_count_true() {
    Order_Model os[];
    Model m = init_model();

    Ride_Factory::produce(os, m);

    return Test::assert(ArraySize(os), m.calculation.count,
                        "test_produce_count_true");
  }

  static Test_Result *test_produce_gap_a_true() {
    Order_Model os[];
    Model m = init_model();

    Ride_Factory::produce(os, m);

    return Test::assert(os[0].price_open - os[1].price_open,
                        m.calculation.gap_a, "test_produce_gap_a_true");
  }

  static Test_Result *test_produce_gap_d_true() {
    Order_Model os[];
    Model m = init_model();

    Ride_Factory::produce(os, m);

    return Test::assert(os[1].price_exit - os[0].price_exit,
                        m.calculation.gap_d, "test_produce_gap_d_true");
  }

  static Test_Result *test_produce_price_exit_true() {
    Order_Model os[];
    Model m = init_model();

    Ride_Factory::produce(os, m);

    return Test::assert(os[0].price_exit, m.calculation.distribution_low,
                        "test_produce_price_exit_true");
  }

  static Test_Result *test_produce_price_open_true() {
    Order_Model os[];
    Model m = init_model();

    Ride_Factory::produce(os, m);

    return Test::assert(os[0].price_open, m.calculation.accumulation_high,
                        "test_produce_price_open_true");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {
        test_produce_count_true, test_produce_gap_a_true,
        test_produce_gap_d_true, test_produce_price_exit_true,
        test_produce_price_open_true};

    return Test::run(tests, Test_Config("Ride Factory Test", detail));
  }
};
