#include <TPO\TPO_Calculator.mqh>
#include <Test\Test.mqh>

class TPO_Calculator_Test {
private:
  static TPO_Model get_calculated() {
    TPO_Level_Model level_models[5];
    TPO_Model tpo_model = {};
    tpo_model.average_multiplier = 1;

    init(level_models);

    return TPO_Calculator::calculate(tpo_model, level_models);
  }

  static void init(TPO_Level_Model &level_models[]) {
    level_models[0].price = 4500.0;
    level_models[0].frequency = 1;

    level_models[1].price = 4490.0;
    level_models[1].frequency = 2;

    level_models[2].price = 4480.0;
    level_models[2].frequency = 3;

    level_models[3].price = 4470.0;
    level_models[3].frequency = 3;

    level_models[4].price = 4460.0;
    level_models[4].frequency = 1;
  }

  static void init(Candle_Model &candle_models[]) {
    candle_models[0].o.h = 4490.0;
    candle_models[0].o.l = 4465.0;

    candle_models[1].o.h = 4505.0;
    candle_models[1].o.l = 4475.0;

    candle_models[2].o.h = 4485.0;
    candle_models[2].o.l = 4455.0;
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_calculate_average_frequency_true,
                                     test_calculate_poc_true,
                                     test_calculate_vah_true,
                                     test_calculate_val_true,
                                     test_calculate_range_true,
                                     test_count_frequency_true};

    return Test::run(tests, Test_Config("TPO Calculator Test", detail));
  }

  static Test_Result *test_calculate_average_frequency_true() {
    TPO_Model tpo_model = get_calculated();
    bool result = tpo_model.average_frequency == 2.0;

    return Test::assert(result, true, "test_calculate_average_frequency_true");
  }

  static Test_Result *test_calculate_poc_true() {
    TPO_Model tpo_model = get_calculated();
    bool result = tpo_model.poc == 4480.0;

    return Test::assert(result, true, "test_calculate_poc_true");
  }

  static Test_Result *test_calculate_vah_true() {
    TPO_Model tpo_model = get_calculated();
    bool result = tpo_model.vah == 4490.0;

    return Test::assert(result, true, "test_calculate_vah_true");
  }

  static Test_Result *test_calculate_val_true() {
    TPO_Model tpo_model = get_calculated();
    bool result = tpo_model.val == 4470.0;

    return Test::assert(result, true, "test_calculate_val_true");
  }

  static Test_Result *test_calculate_range_true() {
    Candle_Model candle_models[3];
    TPO_Model tpo_model = {};

    init(candle_models);

    TPO_Calculator::calculate_range(tpo_model, candle_models);

    bool result =
        tpo_model.range_high == 4505.0 && tpo_model.range_low == 4455.0;

    return Test::assert(result, true, "test_calculate_range_true");
  }

  static Test_Result *test_count_frequency_true() {
    Candle_Model candle_models[3];
    TPO_Level_Model level_models[5];
    int expected[] = {1, 2, 3, 2, 1};
    double prices[] = {4500.0, 4490.0, 4480.0, 4470.0, 4460.0};

    init(candle_models);

    for (int i = 0; i < ArraySize(level_models); i++) {
      level_models[i].price = prices[i];
      level_models[i].frequency = 0;
    }

    TPO_Calculator::count_frequency(level_models, candle_models);

    bool result = true;

    for (int i = 0; i < ArraySize(level_models); i++) {
      result = result && level_models[i].frequency == expected[i];
    }

    return Test::assert(result, true, "test_count_frequency_true");
  }
};
