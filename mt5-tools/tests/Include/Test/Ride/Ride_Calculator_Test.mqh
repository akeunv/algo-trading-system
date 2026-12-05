#include <Ride\Ride_Calculator.mqh>
#include <Test\Test.mqh>

class Ride_Calculator_Test : Ride_Calculator {
private:
  static void receive_positions_stub(Position_Model &outs[]) {
    ArrayResize(outs, 3);

    outs[0] = Position_Model();
    outs[0].name = "RD 4500.0";
    outs[0].price_exit = 4900.0;

    outs[1] = Position_Model();
    outs[1].name = "RD 4499.0";
    outs[1].price_exit = 4910.0;

    outs[2] = Position_Model();
    outs[2].name = "G 4400.0";
    outs[2].price_exit = 5000.0;
  }

  static Model init_model() {
    Model out = Model();

    out.requirement.prefix = "RD";
    out.calculation.distribution_low = 4900.0;
    out.calculation.gap_d = 10.0;
    out.api.receive_positions = receive_positions_stub;

    return out;
  }

protected:
  static Test_Result *test_calculate_distribution_low_true() {
    return Test::assert(
        Ride_Calculator::calculate_distribution_low(init_model()), 4920.0,
        "test_calculate_distribution_low_true");
  }

  static Test_Result *test_calculate_distribution_low_without_positions() {
    Model m = init_model();
    m.api.receive_positions = NULL;

    return Test::assert(Ride_Calculator::calculate_distribution_low(m), 4900.0,
                        "test_calculate_distribution_low_without_positions");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {
        test_calculate_distribution_low_true,
        test_calculate_distribution_low_without_positions};

    return Test::run(tests, Test_Config("Ride Calculator Test", detail));
  }
};
