#include <Engine\API_Service_Receiver.mqh>
#include <Indicator\Indicator_Buffer.mqh>
#include <Test\Test.mqh>

// Checks the terminal history reads on the daily candles of the chart symbol.
// The expected values come from the terminal by another way.
class API_Service_Receiver_Test {
private:
  static datetime at() {
    // clang-format off
    return D'2026-01-15';
    // clang-format on
  }

  static int shift_of_at() { return iBarShift(_Symbol, PERIOD_D1, at()); }

  static string unknown() { return "NO_SUCH_SYMBOL"; }

  // ATR(14) as the mean true range of 14 bars from the shift.
  static double expected_atr(const int shift) {
    MqlRates rs[] = {};

    if (CopyRates(_Symbol, PERIOD_D1, shift, 15, rs) != 15)
      return -1.0;

    double sum = 0.0;

    // CopyRates returns the oldest first, rs[14] is the bar at the shift.
    for (int i = 1; i < 15; i++) {
      double c = rs[i - 1].close;

      sum += MathMax(rs[i].high, c) - MathMin(rs[i].low, c);
    }

    return sum / 14;
  }

  // EMA(21) of the bar after the shift, from a handle without a shift.
  static double expected_ema(const int shift) {
    double out = -1.0;
    int h = iMA(_Symbol, PERIOD_D1, 21, 0, MODE_EMA, PRICE_CLOSE);

    Indicator_Buffer::read(h, 0, shift + 1, out);

    return out;
  }

protected:
  // The candles at the reference time are the oldest first and end shift
  // bars before the bar at that time.
  static Test_Result *test_receive_at() {
    Candle_Model cs[];
    int s = shift_of_at();

    API_Service_Receiver::receive(cs, _Symbol, PERIOD_D1, 1, 2, at());

    bool ok = ArraySize(cs) == 2 &&
              cs[0].o.t == iTime(_Symbol, PERIOD_D1, s + 2) &&
              cs[1].o.t == iTime(_Symbol, PERIOD_D1, s + 1) &&
              cs[1].o.c == iClose(_Symbol, PERIOD_D1, s + 1);

    return Test::assert(ok, true, "test_receive_at");
  }

  static Test_Result *test_receive_now() {
    Candle_Model cs[];

    API_Service_Receiver::receive(cs, _Symbol, PERIOD_D1, 0, 1, 0);

    return Test::assert(ArraySize(cs) == 1 &&
                            cs[0].o.t == iTime(_Symbol, PERIOD_D1, 0),
                        true, "test_receive_now");
  }

  static Test_Result *test_receive_atr_at() {
    double a = 0.0;
    bool ok =
        API_Service_Receiver::receive_atr(a, _Symbol, PERIOD_D1, 14, at());

    if (ok == false)
      return Test::assert(ok, true, "test_receive_atr_at");

    return Test::assert_near(a, expected_atr(shift_of_at()), 1e-6,
                             "test_receive_atr_at");
  }

  // The current bar changes with each tick, so the test compares only when
  // the expected value is the same before and after the read.
  static Test_Result *test_receive_atr_now() {
    for (int attempt = 0; attempt < 5; attempt++) {
      double a = 0.0;
      double e1 = expected_atr(0);

      bool ok = API_Service_Receiver::receive_atr(a, _Symbol, PERIOD_D1, 14, 0);

      double e2 = expected_atr(0);

      if (e1 == e2)
        return ok ? Test::assert_near(a, e1, 1e-6, "test_receive_atr_now")
                  : Test::assert(ok, true, "test_receive_atr_now");
    }

    return Test::assert(false, true, "test_receive_atr_now");
  }

  static Test_Result *test_receive_ema_at() {
    double e = 0.0;
    bool ok =
        API_Service_Receiver::receive_ema(e, _Symbol, PERIOD_D1, 21, at());

    if (ok == false)
      return Test::assert(ok, true, "test_receive_ema_at");

    return Test::assert_near(e, expected_ema(shift_of_at()), 1e-6,
                             "test_receive_ema_at");
  }

  static Test_Result *test_receive_ema_now() {
    double e = 0.0;
    bool ok = API_Service_Receiver::receive_ema(e, _Symbol, PERIOD_D1, 21, 0);

    if (ok == false)
      return Test::assert(ok, true, "test_receive_ema_now");

    return Test::assert_near(e, expected_ema(0), 1e-6, "test_receive_ema_now");
  }

  // Candles older than the history of the terminal: no candles.
  static Test_Result *test_receive_beyond_history() {
    Candle_Model cs[];
    int s = Bars(_Symbol, PERIOD_D1) + 10;

    API_Service_Receiver::receive(cs, _Symbol, PERIOD_D1, s, 2, 0);

    return Test::assert(ArraySize(cs), 0, "test_receive_beyond_history");
  }

  // The oldest bar and the bar before it: one candle is missing, no candles.
  static Test_Result *test_receive_partly_beyond_history() {
    Candle_Model cs[];
    int s = Bars(_Symbol, PERIOD_D1) - 1;

    if (s < 1)
      return Test::assert(s, 1, "test_receive_partly_beyond_history");

    API_Service_Receiver::receive(cs, _Symbol, PERIOD_D1, s, 2, 0);

    return Test::assert(ArraySize(cs), 0, "test_receive_partly_beyond_history");
  }

  // A symbol without history has no bar at the reference time: no candles.
  static Test_Result *test_receive_no_bar_at() {
    Candle_Model cs[];

    API_Service_Receiver::receive(cs, unknown(), PERIOD_D1, 1, 2, at());

    return Test::assert(ArraySize(cs), 0, "test_receive_no_bar_at");
  }

  // At the oldest bar the terminal has fewer bars than the periods of the
  // ATR(14) and the EMA(200), so both reads fail with out 0.
  static Test_Result *test_receive_at_oldest_bar_fail() {
    datetime t = iTime(_Symbol, PERIOD_D1, Bars(_Symbol, PERIOD_D1) - 1);
    double a = -1.0;
    double e = -1.0;
    bool ka = API_Service_Receiver::receive_atr(a, _Symbol, PERIOD_D1, 14, t);
    bool ke = API_Service_Receiver::receive_ema(e, _Symbol, PERIOD_D1, 200, t);
    bool ok = ka == false && a == 0.0 && ke == false && e == 0.0;

    if (ok == false)
      PrintFormat("test_receive_at_oldest_bar_fail: ATR %s %g, EMA %s %g",
                  (string)ka, a, (string)ke, e);

    return Test::assert(ok, true, "test_receive_at_oldest_bar_fail");
  }

  static Test_Result *test_receive_atr_fail() {
    double a = -1.0;
    bool ok = API_Service_Receiver::receive_atr(a, unknown(), PERIOD_D1, 14, 0);

    return Test::assert(ok == false && a == 0.0, true, "test_receive_atr_fail");
  }

  static Test_Result *test_receive_ema_fail() {
    double e = -1.0;
    bool ok =
        API_Service_Receiver::receive_ema(e, unknown(), PERIOD_D1, 21, at());

    return Test::assert(ok == false && e == 0.0, true, "test_receive_ema_fail");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_receive_at,
                                     test_receive_now,
                                     test_receive_beyond_history,
                                     test_receive_partly_beyond_history,
                                     test_receive_no_bar_at,
                                     test_receive_atr_at,
                                     test_receive_atr_now,
                                     test_receive_atr_fail,
                                     test_receive_at_oldest_bar_fail,
                                     test_receive_ema_at,
                                     test_receive_ema_now,
                                     test_receive_ema_fail};

    return Test::run(tests, Test_Config("API Service Receiver Test", detail));
  }
};
