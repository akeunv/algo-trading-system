#include <Collection\Array.mqh>
#include <Engine\API_Service_Updater.mqh>
#include <Engine\Position_Filter.mqh>
#include <Engine\Position_Filter_Criterion.mqh>
#include <Model\Model.mqh>
#include <String\String.mqh>

class Position_Updater {
private:
  static bool is_position_decreased(const int count_crnt,
                                    const int count_prev) {
    return count_crnt < count_prev;
  }

  static bool is_position_increased(const int count_crnt,
                                    const int count_prev) {
    return count_crnt > count_prev;
  }

  static bool is_position_unequal(const int count_crnt, const int count_prev) {
    return count_crnt != count_prev;
  }

protected:
  // Receives the positions whose names contain requirement.prefix
  // (Position_Filter_Criterion::is_prefix). Overwrites io.filter.criteria
  // with that criterion.
  static void receive_prefixed_positions(Position_Model &outs[], Model &io) {
    io.api.receive_positions(outs);

    ArrayResize(io.filter.criteria, 1);

    io.filter.criteria[0] = Position_Filter_Criterion::is_prefix;

    Position_Filter::filter(outs, io);
  }

  static double get_max_price_exit(const Position_Model &ins[]) {
    double out = 0.0;

    for (int i = 0; i < ArraySize(ins); i++) {
      out = MathMax(out, ins[i].price_exit);
    }

    return out;
  }

  static double get_min_price_exit(const Position_Model &ins[]) {
    double out = 0.0;

    for (int i = 0; i < ArraySize(ins); i++) {
      if (ins[i].price_exit <= 0)
        continue;

      if (out <= 0 || ins[i].price_exit < out)
        out = ins[i].price_exit;
    }

    return out;
  }

  static bool when_update_mode(const ENUM_UPDATE_MODE mode,
                               const int count_crnt, const int count_prev) {
    switch (mode) {
    case UPDATE_DC:
      return is_position_decreased(count_crnt, count_prev);
    case UPDATE_IC:
      return is_position_increased(count_crnt, count_prev);
    case UPDATE_UE:
      return is_position_unequal(count_crnt, count_prev);
    }

    return false;
  }

  static void sort_by_price_exit_desc(Position_Model &ios[]) {
    int c = ArraySize(ios);

    if (c < 1)
      return;

    for (int i = 1; i < c; i++) {
      for (int j = 0; j < i; j++) {
        if (ios[j].price_exit >= ios[i].price_exit)
          continue;

        Position_Model m = ios[j];
        ios[j] = ios[i];
        ios[i] = m;
      }
    }
  }

  static void sort_by_price_open_desc(Position_Model &ios[]) {
    int c = ArraySize(ios);

    if (c < 1)
      return;

    for (int i = 1; i < c; i++) {
      for (int j = 0; j < i; j++) {
        if (ios[j].price_open >= ios[i].price_open)
          continue;

        Position_Model m = ios[j];
        ios[j] = ios[i];
        ios[i] = m;
      }
    }
  }

  static void update(Position_Model &ios[],
                     const Requirement_Model &requirement,
                     const Calculation_Model &calculation) {
    Position_Model ps[];

    double min = get_min_price_exit(ios);
    double p = min;

    if (min <= 0)
      return;

    for (int i = 0; i < ArraySize(ios); i++) {
      Position_Model m = ios[i];

      double e = p - m.price_open;

      if (e < requirement.exit_distance)
        continue;

      m.price_exit = p;
      p += calculation.gap_d;

      Array::add(ps, m);
    }

    Array::copy(ios, ps);
  }

  static void raise_exits(Position_Model &ios[],
                          const Calculation_Model &calculation,
                          const Position_Model::CB cb = NULL) {
    for (int i = 0; i < ArraySize(ios); i++) {
      Position_Model m = ios[i];
      double p = m.price_exit - m.price_open;

      if (p < calculation.exit_distance) {
        m.price_exit = m.price_open + calculation.exit_distance;

        if (NULL != cb)
          cb(m);
      }

      ios[i] = m;
    }
  }

public:
  static ENUM_RESULT update(Model &io) {
    Position_Model ps[];

    receive_prefixed_positions(ps, io);

    int c1 = ArraySize(ps);
    int c2 = io.account.position_count;
    io.account.position_count = c1;

    if (when_update_mode(io.operation.update_mode, c1, c2) == false)
      return NA;

    sort_by_price_open_desc(ps);
    update(ps, io.requirement, io.calculation);

    return API_Service_Updater::update(ps, io.api);
  }
};
