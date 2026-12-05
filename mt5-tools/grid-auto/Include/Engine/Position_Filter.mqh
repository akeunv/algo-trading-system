#include <Collection\Array.mqh>
#include <Model\Model.mqh>

class Position_Filter {
protected:
  static bool is(const Model &in1, const Position_Model &in2) {
    for (int i = 0; i < ArraySize(in1.filter.criteria); i++) {
      if (in1.filter.criteria[i](in1, in2) == false)
        return false;
    }

    return true;
  }

public:
  // Criteria that compare with the market price read in.market, so a caller
  // that uses them receives the market first.
  static int filter(Position_Model &ios[], const Model &in) {
    Position_Model ms[];

    for (int i = 0; i < ArraySize(ios); i++) {
      Position_Model m = ios[i];

      if (is(in, m) == false)
        continue;

      Array::add(ms, m);
    }

    return Array::copy(ios, ms);
  }
};
