#include <Collection\Array.mqh>
#include <Model\Candle_Model.mqh>
#include <TPO\TPO_Level_Model.mqh>
#include <TPO\TPO_Model.mqh>

class TPO_Factory {
public:
  static void load_candles(Candle_Model &candle_models[],
                           const TPO_Model &tpo_model) {
    for (int i = tpo_model.count_candle; i > 0; i--) {
      Candle_Model candle_model = {};
      candle_model.o.h = iHigh(_Symbol, PERIOD_D1, i);
      candle_model.o.l = iLow(_Symbol, PERIOD_D1, i);

      Array::add(candle_models, candle_model);
    }
  }

  static void produce_levels(TPO_Level_Model &level_models[],
                             TPO_Model &tpo_model) {
    double initial =
        tpo_model.range_high - MathMod(tpo_model.range_high, tpo_model.gap);

    for (double price = initial; price >= tpo_model.range_low;
         price -= tpo_model.gap) {
      TPO_Level_Model level_model = {};
      level_model.price = price;
      level_model.frequency = 0;

      Array::add(level_models, level_model);
    }

    tpo_model.count_level = ArraySize(level_models);
  }
};
