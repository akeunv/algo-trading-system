#include <Engine\Null_API.mqh>
#include <Engine\Position_Filter_Criterion.mqh>
#include <Engine\Position_Updater.mqh>
#include <Test\Test.mqh>

int position_updater_test_callbacks = 0;

class Position_Updater_Test : Position_Updater {
private:
  class Position_Stub : Null_API {
  public:
    static void receive(Position_Model &outs[]) { init(outs); }
  };

  // The position opened at 4510 does not have the prefix.
  class Mixed_Position_Stub : Null_API {
  public:
    static void receive(Position_Model &outs[]) {
      init(outs);
      outs[1].name = "X 4510.0";
    }
  };

  static int init(Position_Model &outs[]) {
    int c = 3;

    ArrayResize(outs, c);

    outs[0] = Position_Model();
    outs[0].name = "T 4490.0";
    outs[0].price_exit = 4790.0;
    outs[0].price_open = 4490.0;
    outs[0].volume = 0.1;

    outs[1] = Position_Model();
    outs[1].name = "T 4510.0";
    outs[1].price_exit = 4810.0;
    outs[1].price_open = 4510.0;
    outs[1].volume = 0.1;

    outs[2] = Position_Model();
    outs[2].name = "T 4500.0";
    outs[2].price_exit = 4800.0;
    outs[2].price_open = 4500.0;
    outs[2].volume = 0.1;

    return c;
  }

  static Model init() {
    Model::Filter_Model::CB_Position_Filter_Criterion fs[] = {
        Position_Filter_Criterion::is_in_profit,
        Position_Filter_Criterion::is_prefix,
        Position_Filter_Criterion::is_profitable};

    Model out = Model();
    out.requirement.exit_distance = 0.0;

    return out;
  }

protected:
  static Test_Result *test_sort_fst_index() {
    Position_Model ps[];
    int c = init(ps);

    Position_Updater::sort_by_price_open_desc(ps);

    return Test::assert(ps[0].price_open, 4510.0, "test_sort_fst_index");
  }

  static Test_Result *test_sort_lst_index() {
    Position_Model ps[];
    int c = init(ps);

    Position_Updater::sort_by_price_open_desc(ps);

    return Test::assert(ps[c - 1].price_open, 4490.0, "test_sort_lst_index");
  }

  static Test_Result *test_update_fst_index() {
    Position_Model ps[];
    Model m = Model();
    int c = init(ps);
    m.requirement.exit_distance = 0.0;
    m.calculation.gap_d = 10.0;

    Position_Updater::update(ps, m.requirement, m.calculation);

    return Test::assert(ps[0].price_exit, 4790.0, "test_update_fst_index");
  }

  static Test_Result *test_update_lst_index() {
    Position_Model ps[];
    Model m = Model();
    int c = init(ps);
    m.requirement.exit_distance = 0.0;
    m.calculation.gap_d = 10.0;

    Position_Updater::update(ps, m.requirement, m.calculation);

    return Test::assert(ps[c - 1].price_exit, 4810.0, "test_update_lst_index");
  }

  static Test_Result *test_min_price_exit_without_exits() {
    Position_Model ps[];
    int c = init(ps);

    for (int i = 0; i < c; i++)
      ps[i].price_exit = 0.0;

    return Test::assert(Position_Updater::get_min_price_exit(ps), 0.0,
                        "test_min_price_exit_without_exits");
  }

  static Test_Result *test_update_without_exits() {
    Position_Model ps[];
    Model m = Model();
    int c = init(ps);
    m.requirement.exit_distance = 0.0;
    m.calculation.gap_d = 10.0;

    for (int i = 0; i < c; i++)
      ps[i].price_exit = 0.0;

    Position_Updater::update(ps, m.requirement, m.calculation);

    return Test::assert(ArraySize(ps) == c && ps[0].price_exit == 0.0, true,
                        "test_update_without_exits");
  }

  static string join(const Position_Model &ins[]) {
    string out = "";

    for (int i = 0; i < ArraySize(ins); i++) {
      if (i > 0)
        out += ",";

      out += StringFormat("%.1f:%.1f", ins[i].price_open, ins[i].price_exit);
    }

    return out;
  }

  static void count_callback(Position_Model &io) {
    position_updater_test_callbacks++;
  }

  // The exits are 300, 290 and 300 above the opens after the first step, so
  // the requirement exit distance 295 skips the position opened at 4510. The
  // calculation exit distance (500) is not read here.
  static Test_Result *test_update_skips_below_exit_distance() {
    Position_Model ps[];
    Model m = Model();
    init(ps);
    m.requirement.exit_distance = 295.0;
    m.calculation.exit_distance = 500.0;
    m.calculation.gap_d = 10.0;

    Position_Updater::update(ps, m.requirement, m.calculation);

    string out = join(ps);

    if (out != "4490.0:4790.0,4500.0:4800.0")
      PrintFormat("test_update_skips_below_exit_distance: %s", out);

    return Test::assert(out, "4490.0:4790.0,4500.0:4800.0",
                        "test_update_skips_below_exit_distance");
  }

  // raise_exits raises an exit closer than the calculation exit distance to
  // open + that distance and calls the callback once for each raised exit.
  // The requirement exit distance (1000) is not read here.
  static Test_Result *test_raise_exits() {
    Position_Model ps1[];
    Position_Model ps2[];
    Model m = Model();
    init(ps1);
    init(ps2);
    m.requirement.exit_distance = 1000.0;
    position_updater_test_callbacks = 0;

    m.calculation.exit_distance = 305.0;
    Position_Updater::raise_exits(ps1, m.calculation, count_callback);

    m.calculation.exit_distance = 250.0;
    Position_Updater::raise_exits(ps2, m.calculation, count_callback);

    string out = join(ps1) + " " + join(ps2) + " " +
                 (string)position_updater_test_callbacks;
    string expect = "4490.0:4795.0,4510.0:4815.0,4500.0:4805.0 "
                    "4490.0:4790.0,4510.0:4810.0,4500.0:4800.0 3";

    if (out != expect)
      PrintFormat("test_raise_exits: %s", out);

    return Test::assert(out, expect, "test_raise_exits");
  }

  static Test_Result *test_update_dc_success() {
    Model m = init();

    m.api.receive_market = Null_API::receive;
    m.api.receive_positions = Position_Stub::receive;
    m.api.update = Null_API::update;
    m.operation.update_mode = UPDATE_DC;
    m.requirement.prefix = "T";
    m.market.price = 4600.0;
    m.account.position_count = 4;

    ENUM_RESULT r = Position_Updater::update(m);

    return Test::assert(r, SUCCESS, "test_update_dc_success");
  }

  static Test_Result *test_update_ic_success() {
    Model m = init();

    m.api.receive_market = Null_API::receive;
    m.api.receive_positions = Position_Stub::receive;
    m.api.update = Null_API::update;
    m.operation.update_mode = UPDATE_IC;
    m.requirement.prefix = "T";
    m.market.price = 4600.0;
    m.account.position_count = 2;

    ENUM_RESULT r = Position_Updater::update(m);

    return Test::assert(r, SUCCESS, "test_update_ic_success");
  }

  static Test_Result *test_update_no_na() {
    Model m = init();

    m.api.receive_market = Null_API::receive;
    m.api.receive_positions = Position_Stub::receive;
    m.api.update = Null_API::update;
    m.requirement.prefix = "T";
    m.operation.update_mode = UPDATE_NO;
    m.account.position_count = 2;

    ENUM_RESULT r = Position_Updater::update(m);

    return Test::assert(r, NA, "test_update_no_na");
  }

  static Test_Result *test_update_ue_success() {
    Model m = init();

    m.api.receive_market = Null_API::receive;
    m.api.receive_positions = Position_Stub::receive;
    m.api.update = Null_API::update;
    m.requirement.prefix = "T";
    m.operation.update_mode = UPDATE_UE;
    m.market.price = 4600.0;
    m.account.position_count = 2;

    ENUM_RESULT r = Position_Updater::update(m);

    return Test::assert(r, SUCCESS, "test_update_ue_success");
  }

  // update stores the count of the positions with the prefix (2 of 3).
  static Test_Result *test_update_stores_prefixed_count() {
    Model m = init();

    m.api.receive_market = Null_API::receive;
    m.api.receive_positions = Mixed_Position_Stub::receive;
    m.api.update = Null_API::update;
    m.requirement.prefix = "T";
    m.operation.update_mode = UPDATE_UE;
    m.account.position_count = 7;

    Position_Updater::update(m);

    return Test::assert(m.account.position_count, 2,
                        "test_update_stores_prefixed_count");
  }

  // update stores the count also when the update mode skips the update.
  static Test_Result *test_update_stores_count_on_skip() {
    Model m = init();

    m.api.receive_market = Null_API::receive;
    m.api.receive_positions = Position_Stub::receive;
    m.api.update = Null_API::update;
    m.requirement.prefix = "T";
    m.operation.update_mode = UPDATE_NO;
    m.account.position_count = 2;

    ENUM_RESULT r = Position_Updater::update(m);

    string out =
        StringFormat("%s %d", EnumToString(r), m.account.position_count);

    return Test::assert(out, "NA 3", "test_update_stores_count_on_skip");
  }

  // update replaces the two criteria with the prefix criterion. With
  // is_in_profit kept, no position would pass at the market price 4000.
  static Test_Result *test_update_replaces_criteria() {
    Model m = init();
    Model::Filter_Model::CB_Position_Filter_Criterion fs[] = {
        Position_Filter_Criterion::is_in_profit,
        Position_Filter_Criterion::is_in_profit};

    m.api.receive_market = Null_API::receive;
    m.api.receive_positions = Position_Stub::receive;
    m.api.update = Null_API::update;
    m.requirement.prefix = "T";
    m.operation.update_mode = UPDATE_UE;
    m.market.price = 4000.0;
    m.account.position_count = 2;

    Array::copy(m.filter.criteria, fs);

    Position_Updater::update(m);

    string out = StringFormat("%d %d", ArraySize(m.filter.criteria),
                              m.account.position_count);

    return Test::assert(out, "1 3", "test_update_replaces_criteria");
  }

public:
  static Test_Result *run(const bool detail = false) {
    Test_Result::Function tests[] = {test_sort_fst_index,
                                     test_sort_lst_index,

                                     test_update_fst_index,
                                     test_update_lst_index,
                                     test_min_price_exit_without_exits,
                                     test_update_without_exits,
                                     test_update_skips_below_exit_distance,
                                     test_raise_exits,

                                     test_update_dc_success,
                                     test_update_ic_success,
                                     test_update_no_na,
                                     test_update_ue_success,
                                     test_update_stores_prefixed_count,
                                     test_update_stores_count_on_skip,
                                     test_update_replaces_criteria};

    return Test::run(tests, Test_Config("Position Updater Test", detail));
  }
};
