#include <TPO\TPO_Calculator.mqh>
#include <TPO\TPO_Factory.mqh>
#include <TPO\TPO_Map.mqh>
#include <TPO\TPO_Print.mqh>

class TPO_Controller {
public:
  static TPO_Model calculate(TPO_Level_Model &outs[], const TPO_Config &in) {
    Candle_Model c_models[];
    TPO_Model out = TPO_Map::from_config(in);

    TPO_Factory::load_candles(c_models, out);
    TPO_Calculator::calculate_range(out, c_models);
    TPO_Factory::produce_levels(outs, out);
    TPO_Calculator::count_frequency(outs, c_models);
    TPO_Calculator::calculate(out, outs);

    return out;
  }

  static void print(const TPO_Level_Model &ins[], const TPO_Model &in) {
    TPO_Print::print(ins, in);
  }
};
