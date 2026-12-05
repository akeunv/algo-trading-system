#include <TPO\TPO_Factory.mqh>
#include <Test\Test.mqh>

class TPO_Factory_Test {
private:
  static TPO_Model init_model() {
    TPO_Model model = {};

    model.gap = 10;
    model.range_high = 4595;
    model.range_low = 4495;
    model.count_candle = 30;

    return model;
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_load_candles_count_true,
                                     test_produce_levels_count_true};

    return Test::run(tests, Test_Config("TPO Factory Test", detail));
  }

  static Test_Result *test_load_candles_count_true() {
    Candle_Model candle_models[];
    TPO_Model tpo_model = init_model();

    TPO_Factory::load_candles(candle_models, tpo_model);

    bool result = ArraySize(candle_models) == tpo_model.count_candle;

    return Test::assert(result, true, "test_load_candles_count_true");
  }

  static Test_Result *test_produce_levels_count_true() {
    TPO_Level_Model level_models[];
    TPO_Model tpo_model = init_model();

    TPO_Factory::produce_levels(level_models, tpo_model);

    bool result = 10 == tpo_model.count_level &&
                  ArraySize(level_models) == tpo_model.count_level;

    return Test::assert(result, true, "test_produce_levels_count_true");
  }
};
