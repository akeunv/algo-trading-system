#include <Grid_Strategy\Grid_Trend.mqh>
#include <Test\History_Stub.mqh>
#include <Test\Test.mqh>

class Grid_Trend_Test {
private:
  static Model init() {
    Model out = Model();

    out.calculation.symbol = _Symbol;
    out.calculation.timeframe = PERIOD_H1;
    out.api.at = NULL;

    History_Stub::reset();
    History_Stub::connect(out.api);

    return out;
  }

  // Runs Grid_Trend::indicate on three H1 candles and returns the candle
  // check and the moving average check. The candle at shift 1 opens at 100
  // and closes at 110. The values of the passing case are h2 100, h1 112,
  // l1 95, l0 100, an ATR of 5 and EMAs of 3, 2 and 1.
  static string run_indicate(const double atr, const double h2, const double h1,
                             const double l1, const double l0, const double e21,
                             const double e50, const double e200) {
    Model m = init();

    History_Stub::add(PERIOD_H1, 2, 90.0, h2, 85.0, 95.0);
    History_Stub::add(PERIOD_H1, 1, 100.0, h1, l1, 110.0);
    History_Stub::add(PERIOD_H1, 0, 110.0, 111.0, l0, 111.0);

    history_stub_atr = atr;
    history_stub_ema_21 = e21;
    history_stub_ema_50 = e50;
    history_stub_ema_200 = e200;

    Grid_Trend::indicate(m);

    return StringFormat("%s %s", EnumToString(m.indication.trend_candle),
                        EnumToString(m.indication.trend_ma));
  }

protected:
  static Test_Result *test_indicate_success() {
    return Test::assert(run_indicate(5, 100, 112, 95, 100, 3, 2, 1),
                        "SUCCESS SUCCESS", "test_indicate_success");
  }

  // The body (10) must be larger than the ATR.
  static Test_Result *test_indicate_body_equal_to_atr() {
    return Test::assert(run_indicate(10, 100, 112, 95, 100, 3, 2, 1),
                        "FAIL SUCCESS", "test_indicate_body_equal_to_atr");
  }

  // Twice the body (20) may equal the range of the candle.
  static Test_Result *test_indicate_range_equal_to_twice_body() {
    return Test::assert(run_indicate(5, 100, 115, 95, 100, 3, 2, 1),
                        "SUCCESS SUCCESS",
                        "test_indicate_range_equal_to_twice_body");
  }

  static Test_Result *test_indicate_range_above_twice_body() {
    return Test::assert(run_indicate(5, 100, 116, 95, 100, 3, 2, 1),
                        "FAIL SUCCESS", "test_indicate_range_above_twice_body");
  }

  static Test_Result *test_indicate_high_equal_to_previous_high() {
    return Test::assert(run_indicate(5, 112, 112, 95, 100, 3, 2, 1),
                        "FAIL SUCCESS",
                        "test_indicate_high_equal_to_previous_high");
  }

  static Test_Result *test_indicate_low_equal_to_previous_low() {
    return Test::assert(run_indicate(5, 100, 112, 95, 95, 3, 2, 1),
                        "FAIL SUCCESS",
                        "test_indicate_low_equal_to_previous_low");
  }

  static Test_Result *test_indicate_ema_21_equal_to_ema_50() {
    return Test::assert(run_indicate(5, 100, 112, 95, 100, 2, 2, 1),
                        "SUCCESS FAIL", "test_indicate_ema_21_equal_to_ema_50");
  }

  static Test_Result *test_indicate_ema_50_equal_to_ema_200() {
    return Test::assert(run_indicate(5, 100, 112, 95, 100, 3, 1, 1),
                        "SUCCESS FAIL",
                        "test_indicate_ema_50_equal_to_ema_200");
  }

  // Without candles the candle check is UNDEFINED and indicate fails.
  static Test_Result *test_indicate_without_candles() {
    Model m = init();

    history_stub_ema_21 = 3;
    history_stub_ema_50 = 2;
    history_stub_ema_200 = 1;

    ENUM_RESULT r = Grid_Trend::indicate(m);

    return Test::assert(StringFormat("%s %s %s", EnumToString(r),
                                     EnumToString(m.indication.trend_candle),
                                     EnumToString(m.indication.trend_ma)),
                        "FAIL UNDEFINED SUCCESS",
                        "test_indicate_without_candles");
  }

  // Without the current bar the candle check is UNDEFINED.
  static Test_Result *test_indicate_without_current_bar() {
    Model m = init();

    History_Stub::add(PERIOD_H1, 2, 90.0, 100.0, 85.0, 95.0);
    History_Stub::add(PERIOD_H1, 1, 100.0, 112.0, 95.0, 110.0);

    Grid_Trend::indicate(m);

    return Test::assert(m.indication.trend_candle, UNDEFINED,
                        "test_indicate_without_current_bar");
  }

  // A failed ATR read leaves the candle check UNDEFINED and indicate fails.
  static Test_Result *test_indicate_atr_read_fail() {
    Model m = init();

    History_Stub::add(PERIOD_H1, 2, 90.0, 100.0, 85.0, 95.0);
    History_Stub::add(PERIOD_H1, 1, 100.0, 112.0, 95.0, 110.0);
    History_Stub::add(PERIOD_H1, 0, 110.0, 111.0, 100.0, 111.0);

    history_stub_atr = 5;
    history_stub_atr_ok = false;
    history_stub_ema_21 = 3;
    history_stub_ema_50 = 2;
    history_stub_ema_200 = 1;

    ENUM_RESULT r = Grid_Trend::indicate(m);

    return Test::assert(StringFormat("%s %s %s", EnumToString(r),
                                     EnumToString(m.indication.trend_candle),
                                     EnumToString(m.indication.trend_ma)),
                        "FAIL UNDEFINED SUCCESS",
                        "test_indicate_atr_read_fail");
  }

  // A failed EMA read leaves the moving average check UNDEFINED.
  static Test_Result *test_indicate_ema_read_fail() {
    Model m = init();

    History_Stub::add(PERIOD_H1, 2, 90.0, 100.0, 85.0, 95.0);
    History_Stub::add(PERIOD_H1, 1, 100.0, 112.0, 95.0, 110.0);
    History_Stub::add(PERIOD_H1, 0, 110.0, 111.0, 100.0, 111.0);

    history_stub_atr = 5;
    history_stub_ema_21 = 3;
    history_stub_ema_50 = 2;
    history_stub_ema_200 = 1;
    history_stub_ema_fail_period = 50;

    ENUM_RESULT r = Grid_Trend::indicate(m);

    return Test::assert(StringFormat("%s %s %s", EnumToString(r),
                                     EnumToString(m.indication.trend_candle),
                                     EnumToString(m.indication.trend_ma)),
                        "FAIL SUCCESS UNDEFINED",
                        "test_indicate_ema_read_fail");
  }

  // indicate passes the reference time to the reads and reads ATR(14).
  static Test_Result *test_indicate_reference_time() {
    Model m = init();
    // clang-format off
    m.api.at = D'2026-01-15 10:00';
    // clang-format on

    History_Stub::add(PERIOD_H1, 2, 90.0, 100.0, 85.0, 95.0);
    History_Stub::add(PERIOD_H1, 1, 100.0, 112.0, 95.0, 110.0);
    History_Stub::add(PERIOD_H1, 0, 110.0, 111.0, 100.0, 111.0);

    Grid_Trend::indicate(m);

    return Test::assert(
        history_stub_at == m.api.at && history_stub_atr_at == m.api.at &&
            history_stub_ema_at == m.api.at && history_stub_atr_period == 14,
        true, "test_indicate_reference_time");
  }

  // calculate reads the previous candle of calculation.timeframe. The expiry
  // is the end of the current bar and the price minimum is the floor of the
  // previous low.
  static Test_Result *test_calculate() {
    Model m = init();
    // clang-format off
    datetime t = D'2026-01-15 10:00';
    // clang-format on

    History_Stub::add(PERIOD_H1, 1, 1230.0, 1240.0, 1234.7, 1238.0, t);

    ENUM_RESULT r = Grid_Trend::calculate(m);

    bool ok = r == SUCCESS && history_stub_timeframe == PERIOD_H1 &&
              m.calculation.expiry == t + 3600 &&
              m.requirement.price_min == 1234.0;

    return Test::assert(ok, true, "test_calculate");
  }

  static Test_Result *test_calculate_without_candle() {
    Model m = init();

    return Test::assert(Grid_Trend::calculate(m), FAIL,
                        "test_calculate_without_candle");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_indicate_success,
                                     test_indicate_body_equal_to_atr,
                                     test_indicate_range_equal_to_twice_body,
                                     test_indicate_range_above_twice_body,
                                     test_indicate_high_equal_to_previous_high,
                                     test_indicate_low_equal_to_previous_low,
                                     test_indicate_ema_21_equal_to_ema_50,
                                     test_indicate_ema_50_equal_to_ema_200,
                                     test_indicate_without_candles,
                                     test_indicate_without_current_bar,
                                     test_indicate_atr_read_fail,
                                     test_indicate_ema_read_fail,
                                     test_indicate_reference_time,
                                     test_calculate,
                                     test_calculate_without_candle};

    return Test::run(tests, Test_Config("Grid Trend Test", detail));
  }
};
