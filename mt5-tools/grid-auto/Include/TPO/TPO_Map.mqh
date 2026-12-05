#include <TPO\TPO_Config.mqh>
#include <TPO\TPO_Model.mqh>

class TPO_Map {
public:
  static TPO_Model from_config(const TPO_Config &config) {
    TPO_Model model = {};
    model.count_candle = iBarShift(_Symbol, PERIOD_D1, config.date_begin);
    model.gap = config.gap;
    model.average_multiplier = config.average_multiplier;

    return model;
  }
};
