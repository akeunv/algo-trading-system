#include <Grid_Range\Grid_Range_Config.mqh>
#include <Grid_Range\Grid_Range_Model.mqh>

class Grid_Range_Map {
public:
  static Grid_Range_Model from_config(const Grid_Range_Config &in) {
    Grid_Range_Model out = {};
    out.gap = in.gap;
    out.rah = in.rah;
    out.ral = in.ral;
    out.volume = in.volume;

    return out;
  }
};
