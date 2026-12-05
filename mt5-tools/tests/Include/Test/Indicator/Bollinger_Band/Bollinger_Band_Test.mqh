#include <Engine\Bollinger_Band_Indicator.mqh>
#include <Test\Test.mqh>

class Bollinger_Band_Test {
private:
  static int get_shift() {
    // clang-format off
    return Bars(_Symbol, PERIOD_D1, D'2025.12.05', TimeCurrent()) - 1;
    // clang-format on
  }

  static Bollinger_Band_Model get_expected() {
    Bollinger_Band_Model out = {};
    double closes[] = {};
    double sum = 0.0;
    double squares = 0.0;

    if (CopyClose(_Symbol, PERIOD_D1, get_shift(), 20, closes) != 20)
      return out;

    for (int i = 0; i < 20; i++)
      sum += closes[i];

    out.o.mid = sum / 20;

    for (int i = 0; i < 20; i++)
      squares += MathPow(closes[i] - out.o.mid, 2);

    out.o.top = out.o.mid + 2.0 * MathSqrt(squares / 20);
    out.o.bot = out.o.mid - 2.0 * MathSqrt(squares / 20);

    return out;
  }

  static Bollinger_Band_Model get_actual() {
    Bollinger_Band_Model m = {};
    m.i.timeframe = PERIOD_D1;
    m.i.period = 20;
    m.i.deviation = 2.0;
    m.i.shift = get_shift();

    Bollinger_Band_Indicator::indicate(m);

    return m;
  }

public:
  static Test_Result *run(const bool detail = false) {
    Test_Result::Function tests[] = {test_get_bottom_true, test_get_middle_true,
                                     test_get_top_true};

    return Test::run(tests, Test_Config("Bollinger Band Test", detail));
  }

  static Test_Result *test_get_bottom_true() {
    double expect = get_expected().o.bot;
    double actual = get_actual().o.bot;

    return Test::assert_near(actual, expect, 1e-6, "test_get_bottom_true");
  }

  static Test_Result *test_get_middle_true() {
    double expect = get_expected().o.mid;
    double actual = get_actual().o.mid;

    return Test::assert_near(actual, expect, 1e-6, "test_get_middle_true");
  }

  static Test_Result *test_get_top_true() {
    double expect = get_expected().o.top;
    double actual = get_actual().o.top;

    return Test::assert_near(actual, expect, 1e-6, "test_get_top_true");
  }
};
