#include <Model\Candle_Model.mqh>
#include <TPO\TPO_Level_Model.mqh>
#include <TPO\TPO_Model.mqh>

class TPO_Calculator {
private:
  static double
  calculate_average_frequency(const TPO_Level_Model &level_models[]) {
    double total = 0;
    int count = ArraySize(level_models);

    for (int i = 0; i < count; i++) {
      TPO_Level_Model m = level_models[i];
      total += m.frequency;
    }

    return total / count;
  }

  static double
  calculate_average_frequency(const TPO_Level_Model &level_models[],
                              const TPO_Model &tpo_model) {
    return calculate_average_frequency(level_models) *
           tpo_model.average_multiplier;
  }

  static double calculate_poc(const TPO_Level_Model &level_models[]) {
    TPO_Level_Model result = level_models[0];

    for (int i = 0; i < ArraySize(level_models); i++) {
      TPO_Level_Model m = level_models[i];

      if (result.frequency < m.frequency)
        result = m;
    }

    return result.price;
  }

  static double calculate_vah(const TPO_Level_Model &level_models[],
                              const TPO_Model &tpo_model) {
    double average = calculate_average_frequency(level_models, tpo_model);

    for (int i = 0; i < ArraySize(level_models); i++) {
      TPO_Level_Model m = level_models[i];

      if (average <= m.frequency)
        return m.price;
    }

    return average;
  }

  static double calculate_val(const TPO_Level_Model &level_models[],
                              const TPO_Model &tpo_model) {
    double average = calculate_average_frequency(level_models, tpo_model);

    for (int i = ArraySize(level_models) - 1; 0 <= i; i--) {
      TPO_Level_Model m = level_models[i];

      if (average <= m.frequency)
        return m.price;
    }

    return average;
  }

  static double calculate_range_high(const Candle_Model &candle_models[]) {
    double range_high = candle_models[0].o.h;

    for (int i = 0; i < ArraySize(candle_models); i++) {
      range_high = MathMax(range_high, candle_models[i].o.h);
    }

    return range_high;
  }

  static double calculate_range_low(const Candle_Model &candle_models[]) {
    double range_low = candle_models[0].o.l;

    for (int i = 0; i < ArraySize(candle_models); i++) {
      range_low = MathMin(range_low, candle_models[i].o.l);
    }

    return range_low;
  }

  static bool is_in_range(const Candle_Model &c_model,
                          const TPO_Level_Model &l_model) {
    return c_model.o.l <= l_model.price && l_model.price <= c_model.o.h;
  }

public:
  static void calculate_range(TPO_Model &tpo_model,
                              const Candle_Model &candle_models[]) {
    tpo_model.range_high = calculate_range_high(candle_models);
    tpo_model.range_low = calculate_range_low(candle_models);
  }

  static void count_frequency(TPO_Level_Model &level_models[],
                              const Candle_Model &candle_models[]) {
    for (int i = 0; i < ArraySize(level_models); i++) {
      for (int j = 0; j < ArraySize(candle_models); j++) {
        if (is_in_range(candle_models[j], level_models[i]))
          level_models[i].frequency++;
      }
    }
  }

  static TPO_Model calculate(TPO_Model &tpo_model,
                             const TPO_Level_Model &level_models[]) {
    tpo_model.average_frequency =
        calculate_average_frequency(level_models, tpo_model);
    tpo_model.poc = calculate_poc(level_models);
    tpo_model.vah = calculate_vah(level_models, tpo_model);
    tpo_model.val = calculate_val(level_models, tpo_model);

    return tpo_model;
  }
};
