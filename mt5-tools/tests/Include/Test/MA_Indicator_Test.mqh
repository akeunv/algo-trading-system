#include <Engine\MA_Indicator.mqh>
#include <Test\Test.mqh>

class MA_Indicator_Test : MA_Indicator {
private:
  static MA_Model init_im() {
    MA_Model out = {};

    out.i.symbol = _Symbol;
    out.i.timeframe = PERIOD_D1;
    out.i.period = 20;
    out.i.shift = 1;
    // clang-format off
    out.i.at = D'2026-01-16';
    // clang-format on

    return out;
  }

  static double expected_sma() {
    // clang-format off
    int first = iBarShift(_Symbol, PERIOD_D1, D'2026-01-16') + 1;
    // clang-format on
    double sum = 0.0;
    double closes[] = {};

    if (CopyClose(_Symbol, PERIOD_D1, first, 20, closes) != 20)
      return -1.0;

    for (int i = 0; i < 20; i++)
      sum += closes[i];

    return sum / 20;
  }

protected:
  static Test_Result *test_indicate_sma() {
    MA_Model m = init_im();

    MA_Indicator::indicate(m);

    return Test::assert_near(m.o.sma, expected_sma(), 1e-6,
                             "test_indicate_sma");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_indicate_sma};

    return Test::run(tests, Test_Config("MA Indicator Test", detail));
  }
};
