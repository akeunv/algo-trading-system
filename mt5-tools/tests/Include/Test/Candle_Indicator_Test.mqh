#include <Engine\Candle_Indicator.mqh>
#include <Test\Test.mqh>

class Candle_Indicator_Test : Candle_Indicator {
private:
  static Candle_Model init_im() {
    Candle_Model out = {};

    out.i.symbol = _Symbol;
    out.i.timeframe = PERIOD_D1;
    out.i.shift = 1;
    // clang-format off
    out.i.at = D'2026-01-15';
    // clang-format on

    return out;
  }

  static MqlRates expected_bar() {
    MqlRates rates[] = {};
    MqlRates out = {};

    // clang-format off
    if (CopyRates(_Symbol, PERIOD_D1, D'2026.01.14', 1, rates) == 1)
      // clang-format on
      out = rates[0];

    return out;
  }

protected:
  static Test_Result *test_indicate_c() {
    Candle_Model m = init_im();

    Candle_Indicator::indicate(m);

    return Test::assert(m.o.c, expected_bar().close, "test_indicate_c");
  }

  static Test_Result *test_indicate_h() {
    Candle_Model m = init_im();

    Candle_Indicator::indicate(m);

    return Test::assert(m.o.h, expected_bar().high, "test_indicate_h");
  }

  static Test_Result *test_indicate_l() {
    Candle_Model m = init_im();

    Candle_Indicator::indicate(m);

    return Test::assert(m.o.l, expected_bar().low, "test_indicate_l");
  }

  static Test_Result *test_indicate_o() {
    Candle_Model m = init_im();

    Candle_Indicator::indicate(m);

    return Test::assert(m.o.o, expected_bar().open, "test_indicate_o");
  }

  static Test_Result *test_indicate_t() {
    Candle_Model m = init_im();

    Candle_Indicator::indicate(m);

    // clang-format off
    return Test::assert(m.o.t, D'2026.01.14 00:00:00', "test_indicate_t");
    // clang-format on
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_indicate_c, test_indicate_h,
                                     test_indicate_l, test_indicate_o,
                                     test_indicate_t};

    return Test::run(tests, Test_Config("Candle Indicator Test", detail));
  }
};
