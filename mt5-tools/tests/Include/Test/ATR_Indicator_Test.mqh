#include <Engine\GATR_Indicator.mqh>
#include <Test\Test.mqh>

class ATR_Indicator_Test : GATR_Indicator {
private:
  static ATR_Model init_im() {
    ATR_Model out = {};

    out.i.symbol = _Symbol;
    out.i.timeframe = PERIOD_D1;

    return out;
  }

  static void produce(Candle_Model &outs[]) {
    ArrayResize(outs, 3);

    outs[0].o.c = 4500.0;
    outs[0].o.o = 4400.0;

    outs[1].o.c = 4450.0;
    outs[1].o.o = 4250.0;

    outs[2].o.c = 4400.0;
    outs[2].o.o = 4100.0;
  }

protected:
  static Test_Result *test_calculate_acr_true() {
    Candle_Model cs[];
    ATR_Model im = {};

    produce(cs);
    GATR_Indicator::calculate(im, cs);

    return Test::assert(im.o.acr, 200.0, "test_calculate_acr_true");
  }

  static Test_Result *test_produce_count_0() {
    Candle_Model cs[];
    ATR_Model im = init_im();

    im.i.period = 0;
    // clang-format off
    im.i.at = D'2025-12-01';
    // clang-format on

    GATR_Indicator::produce(cs, im);

    return Test::assert(ArraySize(cs), 0, "test_produce_count_0");
  }

  static Test_Result *test_produce_count_1() {
    Candle_Model cs[];
    ATR_Model im = init_im();

    im.i.period = 1;
    // clang-format off
    im.i.at = D'2025-12-01';
    // clang-format on

    GATR_Indicator::produce(cs, im);

    return Test::assert(ArraySize(cs), 1, "test_produce_count_1");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_calculate_acr_true,

                                     test_produce_count_0,
                                     test_produce_count_1};

    return Test::run(tests, Test_Config("ATR Indicator Test", detail));
  }
};
