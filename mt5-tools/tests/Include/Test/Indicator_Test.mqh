#include <Engine\API_Service_Receiver.mqh>
#include <Engine\Indicator.mqh>
#include <Test\History_Stub.mqh>
#include <Test\Test.mqh>

class Indicator_Test : Indicator {
private:
  static double expected_acr() {
    // clang-format off
    int first = iBarShift(_Symbol, PERIOD_D1, D'2026-01-15') + 1;
    // clang-format on
    double sum = 0.0;
    MqlRates rates[] = {};

    if (CopyRates(_Symbol, PERIOD_D1, first, 20, rates) != 20)
      return -1.0;

    for (int i = 0; i < 20; i++)
      sum += MathAbs(rates[i].close - rates[i].open);

    return NormalizeDouble(sum / 20, 3);
  }

protected:
  static Test_Result *test_set_daily_atr_20_acr() {
    Model m = Model();

    m.calculation.symbol = _Symbol;
    m.api.receive_candles = API_Service_Receiver::receive;
    // clang-format off
    m.api.at = D'2026-01-15';
    // clang-format on

    Indicator::indicate(m);

    return Test::assert_near(m.indication.daily_atr_20.o.acr, expected_acr(),
                             1e-6, "test_set_daily_atr_20_acr");
  }

  // The candle at shift s opens at 100, closes at 100 + s and has a range of
  // s + 2. The previous daily candle is shift 1, the newest of the 20.
  static Model init_stub(const int count) {
    Model out = Model();

    out.calculation.symbol = _Symbol;
    out.api.at = NULL;

    History_Stub::reset();
    History_Stub::connect(out.api);

    for (int s = 1; s <= count; s++)
      History_Stub::add(PERIOD_D1, s, 100.0, 101.0 + s, 99.0, 100.0 + s);

    return out;
  }

  static Test_Result *test_indicate_from_candles() {
    Model m = init_stub(20);

    ENUM_RESULT r = Indicator::indicate(m);

    string out = StringFormat("%s %.1f %.3f %.3f", EnumToString(r),
                              m.indication.previous_day_candle.o.c,
                              m.indication.daily_atr_20.o.acr,
                              m.indication.daily_atr_20.o.atr);

    return Test::assert(out, "SUCCESS 101.0 10.500 12.500",
                        "test_indicate_from_candles");
  }

  static Test_Result *test_indicate_short_history() {
    Model m = init_stub(19);

    return Test::assert(Indicator::indicate(m), FAIL,
                        "test_indicate_short_history");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_set_daily_atr_20_acr,
                                     test_indicate_from_candles,
                                     test_indicate_short_history};

    return Test::run(tests, Test_Config("Indicator Test", detail));
  }
};
