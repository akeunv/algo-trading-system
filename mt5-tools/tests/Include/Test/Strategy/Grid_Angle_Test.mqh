#include <Engine\Null_API.mqh>
#include <Grid_Strategy\Grid_Angle.mqh>
#include <String\String.mqh>
#include <Test\Test.mqh>

class Grid_Angle_Test {
private:
  static Model init_model() {
    Model out = Model();

    out.api.receive_market = Null_API::receive;

    // clang-format off
    out.calculation.expiry = D'2100-12-31';
    // clang-format on
    out.calculation.gap_a = 5.0;
    out.calculation.exit_distance = 10;
    out.calculation.volume = 0.1;
    out.calculation.count = 5;

    out.market.price = 4500.0;

    out.requirement.prefix = "G";

    return out;
  }

  // The previous day candle and the daily ATR set gap_d. acr (10) differs
  // from atr (3) so reading the wrong ATR field changes the result.
  static string run_calculate(const double open, const double close) {
    Model m = init_model();

    m.requirement.exit_distance = 7.0;
    m.indication.daily_atr_20.o.acr = 10.0;
    m.indication.daily_atr_20.o.atr = 3.0;
    m.indication.previous_day_candle.o.o = open;
    m.indication.previous_day_candle.o.c = close;

    Grid_Angle::calculate(m);

    return StringFormat("%.4f/%.1f", m.calculation.gap_d,
                        m.calculation.exit_distance);
  }

protected:
  // A rising candle (close - open = acr) is 45 degrees: gap_d 1.5.
  static Test_Result *test_calculate_gap_d_bull() {
    string out = run_calculate(0.0, 10.0);

    if (out != "1.5000/7.0")
      PrintFormat("test_calculate_gap_d_bull: %s", out);

    return Test::assert(out, "1.5000/7.0", "test_calculate_gap_d_bull");
  }

  // A falling candle is -45 degrees: gap_d 0.5.
  static Test_Result *test_calculate_gap_d_bear() {
    string out = run_calculate(10.0, 0.0);

    if (out != "0.5000/7.0")
      PrintFormat("test_calculate_gap_d_bear: %s", out);

    return Test::assert(out, "0.5000/7.0", "test_calculate_gap_d_bear");
  }

  static Test_Result *test_produce_count_5() {
    Order_Model os[];
    Model m = init_model();

    Grid_Angle::produce(os, m);

    return Test::assert(ArraySize(os), 5, "test_produce_count_5");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_produce_count_5,
                                     test_calculate_gap_d_bull,
                                     test_calculate_gap_d_bear};

    return Test::run(tests, Test_Config("Grid Angle Test", detail));
  }
};
