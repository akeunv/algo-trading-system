#include <Engine\Initializer.mqh>
#include <Engine\Null_API.mqh>
#include <Engine\Task_Runner.mqh>
#include <Engine\Validator.mqh>
#include <Grid_Strategy\Camarilla.mqh>
#include <Grid_Strategy\Grid.mqh>
#include <Grid_Strategy\Grid_Angle.mqh>
#include <Grid_Strategy\Grid_Light.mqh>
#include <Grid_Strategy\Grid_Linear.mqh>
#include <Grid_Strategy\Grid_Percent.mqh>
#include <Grid_Strategy\Grid_Substitution.mqh>
#include <Grid_Strategy\Grid_Trend.mqh>
#include <Test\History_Stub.mqh>
#include <Test\Test.mqh>

double strategy_configure_test_exits[];
// "exit/stop" of each position the Grid_Trend stub received for update.
string strategy_configure_test_updates[];

class Strategy_Configure_Test {
private:
  typedef void (*Configure)(Model &);

  class Position_Stub : Null_API {
  public:
    static void receive(Position_Model &outs[]) {
      ArrayResize(outs, 3);

      outs[0] = Position_Model();
      outs[0].name = "G 4490.0";
      outs[0].price_exit = 4790.0;
      outs[0].price_open = 4490.0;

      outs[1] = Position_Model();
      outs[1].name = "G 4510.0";
      outs[1].price_exit = 4810.0;
      outs[1].price_open = 4510.0;

      outs[2] = Position_Model();
      outs[2].name = "G 4500.0";
      outs[2].price_exit = 4800.0;
      outs[2].price_open = 4500.0;
    }

    static void update(const Position_Model &in) {
      int c = ArraySize(strategy_configure_test_exits);

      ArrayResize(strategy_configure_test_exits, c + 1);
      strategy_configure_test_exits[c] = in.price_exit;
    }
  };

  // The three positions of Position_Stub and one without the prefix.
  class Mixed_Position_Stub : Null_API {
  public:
    static void receive(Position_Model &outs[]) {
      Position_Stub::receive(outs);

      ArrayResize(outs, 4);

      outs[3] = Position_Model();
      outs[3].name = "X 4505.0";
      outs[3].price_exit = 4805.0;
      outs[3].price_open = 4505.0;
    }
  };

  // Positions with stops for Grid_Trend::update. The stop of each position
  // is set so that only some are below requirement.price_min (4000).
  class Trend_Position_Stub : Null_API {
  public:
    static void receive(Position_Model &outs[]) {
      double opens[] = {4490.0, 4510.0, 4500.0};
      double stops[] = {3900.0, 4100.0, 0.0};

      ArrayResize(outs, 3);

      for (int i = 0; i < 3; i++) {
        outs[i] = Position_Model();
        outs[i].name = StringFormat("G %.1f", opens[i]);
        outs[i].price_open = opens[i];
        outs[i].price_exit = opens[i] + 300.0;
        outs[i].price_stop = stops[i];
      }
    }

    static void update(const Position_Model &in) {
      int c = ArraySize(strategy_configure_test_updates);

      ArrayResize(strategy_configure_test_updates, c + 1);
      strategy_configure_test_updates[c] =
          StringFormat("%.1f/%.1f", in.price_exit, in.price_stop);
    }
  };

  static Model init() {
    Model out = Model();

    out.api.receive_market = Null_API::receive;
    out.api.receive_positions = Position_Stub::receive;
    out.api.update = Position_Stub::update;

    out.requirement.prefix = "G";

    return out;
  }

  // Model() leaves numbers and enums unset, so the tests that read them set
  // them first. The text tests print the actual value when they fail.
  static Test_Result *assert_text(const string actual, const string expect,
                                  const string name) {
    if (actual != expect)
      PrintFormat("%s: actual \"%s\", expected \"%s\"", name, actual, expect);

    return Test::assert(actual, expect, name);
  }

  static bool is_wired(const Model &in) {
    return NULL != in.callback.is_valid && NULL != in.task.calculate &&
           NULL != in.task.produce && NULL != in.task.update;
  }

  static Validation_Model init_validation() {
    Validation_Model out = {};

    out.cost = SUCCESS;
    out.name = SUCCESS;
    out.order_existence = SUCCESS;
    out.position_count_max = SUCCESS;
    out.position_existence = SUCCESS;
    out.price_open_with_max = SUCCESS;
    out.price_open_with_min = SUCCESS;
    out.price_open_with_market = SUCCESS;
    out.trend_candle = SUCCESS;
    out.trend_ma = SUCCESS;
    out.volume_with_max = SUCCESS;
    out.volume_with_min = SUCCESS;

    return out;
  }

  static string to_flag(const bool in) { return in ? "T" : "F"; }

  // One letter per probe: price_open_with_max FAIL, price_open_with_min
  // UNDEFINED, price_open_with_min FAIL, trend_ma FAIL, position_count_max
  // FAIL.
  static string run_is_valid(const Model &in) {
    Validation_Model v1 = init_validation();
    Validation_Model v2 = init_validation();
    Validation_Model v3 = init_validation();
    Validation_Model v4 = init_validation();
    Validation_Model v5 = init_validation();

    v1.price_open_with_max = FAIL;
    v2.price_open_with_min = UNDEFINED;
    v3.price_open_with_min = FAIL;
    v4.trend_ma = FAIL;
    v5.position_count_max = FAIL;

    return to_flag(in.callback.is_valid(v1)) +
           to_flag(in.callback.is_valid(v2)) +
           to_flag(in.callback.is_valid(v3)) +
           to_flag(in.callback.is_valid(v4)) +
           to_flag(in.callback.is_valid(v5));
  }

  // Position_Updater::update follows the update mode: with UPDATE_IC and fewer
  // positions than before it returns NA. The strategies' own update functions
  // run whenever the position count changes. The stubs return three
  // positions, so a previous count of 3 is unchanged.
  static ENUM_RESULT run_update(Model &io, const int position_count = 5) {
    ArrayFree(strategy_configure_test_exits);

    io.operation.update_mode = UPDATE_IC;
    io.account.position_count = position_count;
    io.requirement.price_min = 4000.0;

    return io.task.update(io);
  }

  // Returns calculation.exit_distance and calculation.gap_d after calculate.
  // Grid_Linear::calculate takes the larger of requirement.exit_distance (7)
  // and a distance from the indications (40 here). Grid_Angle::calculate sets
  // gap_d from the indications (0 here). The other strategies copy
  // requirement.exit_distance or leave both values as they were (-1).
  static string run_calculate(Model &io, const double high = 20.0) {
    io.calculation.exit_distance = -1.0;
    io.calculation.gap_d = -1.0;
    io.requirement.exit_distance = 7.0;
    io.indication.daily_atr_20.o.acr = 0.0;
    io.indication.daily_atr_20.o.atr = 0.0;
    io.indication.previous_day_candle.o.c = 0.0;
    io.indication.previous_day_candle.o.h = high;
    io.indication.previous_day_candle.o.l = 0.0;
    io.indication.previous_day_candle.o.o = 0.0;

    io.task.calculate(io);

    return StringFormat("%.1f/%.1f", io.calculation.exit_distance,
                        io.calculation.gap_d);
  }

  // Runs the indicate task on the history stub and returns "-" when the
  // strategy sets no indicate task, otherwise the number of history reads.
  // Indicator::indicate reads the daily candles once. Grid_Trend::indicate
  // reads the candles, the ATR and three EMAs.
  static string run_indicate(Model &io) {
    if (NULL == io.task.indicate)
      return "-";

    History_Stub::reset();
    History_Stub::connect(io.api);

    io.calculation.timeframe = PERIOD_H1;

    for (int s = 1; s <= 20; s++)
      History_Stub::add(PERIOD_D1, s, 0.0, 0.0, 0.0, 0.0);

    for (int s = 0; s <= 2; s++)
      History_Stub::add(PERIOD_H1, s, 0.0, 0.0, 0.0, 0.0);

    io.task.indicate(io);

    return IntegerToString(history_stub_calls);
  }

  static string join_exits() {
    string out = "";

    for (int i = 0; i < ArraySize(strategy_configure_test_exits); i++) {
      if (i > 0)
        out += ",";

      out += DoubleToString(strategy_configure_test_exits[i], 1);
    }

    return out;
  }

  // Returns the five is_valid letters and the update result, for example
  // "FTFTT NA".
  static string describe(Model &io) {
    if (false == is_wired(io))
      return "not wired";

    string v = run_is_valid(io);
    string u = EnumToString(run_update(io));

    return StringFormat("%s %s", v, u);
  }

protected:
  static Test_Result *test_grid() {
    Model m = init();

    Grid::configure(m);

    return Test::assert(describe(m), "FTFTT NA", "test_grid");
  }

  static Test_Result *test_grid_angle() {
    Model m = init();

    Grid_Angle::configure(m);

    return Test::assert(describe(m), "TTTTT NA", "test_grid_angle");
  }

  static Test_Result *test_grid_light() {
    Model m = init();

    Grid_Light::configure(m);

    return Test::assert(describe(m), "TTTTT NA", "test_grid_light");
  }

  static Test_Result *test_grid_linear() {
    Model m = init();

    Grid_Linear::configure(m);

    return Test::assert(describe(m), "TTTTT SUCCESS", "test_grid_linear");
  }

  static Test_Result *test_grid_percent() {
    Model m = init();

    Grid_Percent::configure(m);

    return Test::assert(describe(m), "FFFTT SUCCESS", "test_grid_percent");
  }

  static Test_Result *test_grid_substitution() {
    Model m = init();

    Grid_Substitution::configure(m);

    return Test::assert(describe(m), "TTFTT SUCCESS", "test_grid_substitution");
  }

  static Test_Result *test_grid_trend() {
    Model m = init();

    Grid_Trend::configure(m);

    return Test::assert(describe(m), "TFFFF SUCCESS", "test_grid_trend");
  }

  static Test_Result *test_camarilla() {
    Model m = init();

    Camarilla::configure(m);

    string out = StringFormat("%s %s", describe(m), m.requirement.prefix);

    return Test::assert(out, "TTTTT NA C", "test_camarilla");
  }

  // Grid_Linear::update raises each exit to open + calculation.exit_distance
  // before it spaces the exits from the lowest exit. The lowest exit becomes
  // 4490 + 400 and goes to the position with the highest open price (4510).
  static Test_Result *test_grid_linear_update_exits() {
    Model m = init();

    Grid_Linear::configure(m);

    m.calculation.exit_distance = 400.0;
    m.calculation.gap_d = 10.0;
    m.requirement.exit_distance = 0.0;

    run_update(m);

    return Test::assert(join_exits(), "4890.0,4900.0,4910.0",
                        "test_grid_linear_update_exits");
  }

  // Grid_Trend::calculate reads candles from the terminal and is left out.
  static Test_Result *test_calculate() {
    Configure cs[] = {Grid::configure,         Grid_Angle::configure,
                      Grid_Light::configure,   Grid_Linear::configure,
                      Grid_Percent::configure, Grid_Substitution::configure,
                      Camarilla::configure};

    string out = "";

    for (int i = 0; i < ArraySize(cs); i++) {
      Model m = init();

      cs[i](m);

      if (i > 0)
        out += " ";

      out += run_calculate(m);
    }

    return Test::assert(out,
                        "7.0/-1.0 7.0/0.0 7.0/-1.0 40.0/-1.0 -1.0/-1.0 "
                        "7.0/-1.0 -1.0/-1.0",
                        "test_calculate");
  }

  // Grid_Linear: y = high - low (2), p = y + (y - atr) = 4 is below the
  // requirement exit distance (7), so the calculation keeps 7.
  static Test_Result *test_grid_linear_calculate_min() {
    Model m = init();

    Grid_Linear::configure(m);

    string out = run_calculate(m, 2.0);

    return assert_text(out, "7.0/-1.0", "test_grid_linear_calculate_min");
  }

  // Grid_Linear: y = high - low (20), p = y + (y - atr) = 35 with atr 5. acr
  // (0) differs from atr, so reading acr gives 40.
  static Test_Result *test_grid_linear_calculate_atr() {
    Model m = init();

    Grid_Linear::configure(m);

    m.calculation.exit_distance = -1.0;
    m.requirement.exit_distance = 7.0;
    m.indication.daily_atr_20.o.acr = 0.0;
    m.indication.daily_atr_20.o.atr = 5.0;
    m.indication.previous_day_candle.o.h = 20.0;
    m.indication.previous_day_candle.o.l = 0.0;

    m.task.calculate(m);

    return assert_text(StringFormat("%.1f", m.calculation.exit_distance),
                       "35.0", "test_grid_linear_calculate_atr");
  }

  // Grid_Trend::update, positions sorted by open (4510, 4500, 4490), lowest
  // exit 4790. With gap_a 285 the position opened at 4510 (280 below the
  // lowest exit) loses its exit, the others take 4790 and 4790 + gap_d (10).
  // Then every stop below requirement.price_min (4000) is raised to it.
  static Test_Result *test_grid_trend_update_values() {
    Model m = init();

    Grid_Trend::configure(m);

    m.api.receive_positions = Trend_Position_Stub::receive;
    m.api.update = Trend_Position_Stub::update;
    m.calculation.gap_a = 285.0;
    m.calculation.gap_d = 10.0;
    ArrayFree(strategy_configure_test_updates);

    run_update(m);

    string out = "";

    for (int i = 0; i < ArraySize(strategy_configure_test_updates); i++)
      out += (i > 0 ? "," : "") + strategy_configure_test_updates[i];

    return assert_text(out,
                       "0.0/4100.0,4790.0/0.0,4800.0/3900.0,"
                       "4800.0/4000.0,4790.0/4000.0",
                       "test_grid_trend_update_values");
  }

  // Grid_Substitution::update with gap_a 285 and gap_d 10 gives the same
  // exits as Grid_Trend above: the position 280 below the lowest exit loses
  // its exit.
  static Test_Result *test_grid_substitution_update_values() {
    Model m = init();

    Grid_Substitution::configure(m);

    m.calculation.gap_a = 285.0;
    m.calculation.gap_d = 10.0;

    run_update(m);

    return assert_text(join_exits(), "0.0,4790.0,4800.0",
                       "test_grid_substitution_update_values");
  }

  // Grid_Percent::update keeps these exits and follows the order type: BUY
  // sends the positions from the highest open, SELL from the lowest.
  static Test_Result *test_grid_percent_update_order_type() {
    Model m1 = init();
    Model m2 = init();

    Grid_Percent::configure(m1);
    Grid_Percent::configure(m2);

    m1.calculation.order_type = BUY;
    m2.calculation.order_type = SELL;

    run_update(m1);
    string out = join_exits();

    run_update(m2);
    out += " " + join_exits();

    return assert_text(out, "4810.0,4800.0,4790.0 4790.0,4800.0,4810.0",
                       "test_grid_percent_update_order_type");
  }

  // Grid_Linear, Grid_Percent and Grid_Substitution skip the update when the
  // position count is unchanged and send nothing.
  static Test_Result *test_strategy_update_skips_same_count() {
    Configure cs[] = {Grid_Linear::configure, Grid_Percent::configure,
                      Grid_Substitution::configure};

    string out = "";

    for (int i = 0; i < ArraySize(cs); i++) {
      Model m = init();

      cs[i](m);

      ENUM_RESULT r = run_update(m, 3);

      if (i > 0)
        out += " ";

      out += StringFormat("%s/%d", EnumToString(r),
                          ArraySize(strategy_configure_test_exits));
    }

    return assert_text(out, "NA/0 NA/0 NA/0",
                       "test_strategy_update_skips_same_count");
  }

  // Grid_Trend skips the exits when the position count is unchanged, but
  // still raises the stops below requirement.price_min (4000).
  static Test_Result *test_grid_trend_update_same_count() {
    Model m = init();

    Grid_Trend::configure(m);

    m.api.receive_positions = Trend_Position_Stub::receive;
    m.api.update = Trend_Position_Stub::update;
    ArrayFree(strategy_configure_test_updates);

    ENUM_RESULT r = run_update(m, 3);

    string out = EnumToString(r);

    for (int i = 0; i < ArraySize(strategy_configure_test_updates); i++)
      out += (i > 0 ? "," : " ") + strategy_configure_test_updates[i];

    return assert_text(out, "SUCCESS 4800.0/4000.0,4790.0/4000.0",
                       "test_grid_trend_update_same_count");
  }

  // The strategies' own update functions leave out the position without the
  // prefix and store the count of the other three. Grid_Percent also sends
  // only the three exits.
  static Test_Result *test_strategy_update_filters_prefix() {
    Configure cs[] = {Grid_Percent::configure, Grid_Linear::configure,
                      Grid_Substitution::configure, Grid_Trend::configure};

    string out = "";

    for (int i = 0; i < ArraySize(cs); i++) {
      Model m = init();

      cs[i](m);

      m.api.receive_positions = Mixed_Position_Stub::receive;
      m.calculation.order_type = BUY;
      m.calculation.exit_distance = 400.0;
      m.calculation.gap_a = 285.0;
      m.calculation.gap_d = 10.0;
      m.requirement.exit_distance = 0.0;

      run_update(m);

      if (i == 0)
        out += join_exits();

      out += StringFormat(" %d", m.account.position_count);
    }

    return assert_text(out, "4810.0,4800.0,4790.0 3 3 3 3",
                       "test_strategy_update_filters_prefix");
  }

  static Test_Result *test_indicate() {
    Configure cs[] = {Grid::configure,         Grid_Angle::configure,
                      Grid_Light::configure,   Grid_Linear::configure,
                      Grid_Percent::configure, Grid_Substitution::configure,
                      Grid_Trend::configure,   Camarilla::configure};

    string out = "";

    for (int i = 0; i < ArraySize(cs); i++) {
      Model m = init();

      cs[i](m);

      if (i > 0)
        out += " ";

      out += run_indicate(m);
    }

    return assert_text(out, "- 1 - 1 - - 5 -", "test_indicate");
  }

  static Test_Result *test_configure_replaces_indicate() {
    Model m = init();

    Grid_Trend::configure(m);
    Grid::configure(m);

    return Test::assert(run_indicate(m), "-",
                        "test_configure_replaces_indicate");
  }

  // A round of the Grid strategy reads no history, and both trend checks
  // stay as Initializer sets them (UNDEFINED).
  static Test_Result *test_grid_round_reads_no_history() {
    Model m = init();

    History_Stub::reset();
    History_Stub::connect(m.api);

    Grid::configure(m);

    m.api.receive_orders = Null_API::receive;
    m.calculation.count = 1;
    m.calculation.gap_a = 1.0;
    // Null_API does not set the price, and validate fails on a price of 0.
    m.market.price = 4500.0;
    m.indication.trend_candle = UNDEFINED;
    m.indication.trend_ma = UNDEFINED;
    m.task.validate = Validator::validate;

    Task_Runner::run(m);

    string out = StringFormat("%d %s %s", history_stub_calls,
                              EnumToString(m.validation.trend_candle),
                              EnumToString(m.validation.trend_ma));

    return assert_text(out, "0 UNDEFINED UNDEFINED",
                       "test_grid_round_reads_no_history");
  }

  static Test_Result *test_configure_replaces_update() {
    Model m = init();

    Grid_Linear::configure(m);
    Grid::configure(m);

    return Test::assert(run_update(m), NA, "test_configure_replaces_update");
  }

  // Initializer wires the Grid strategy. The test replaces the terminal API
  // with the stubs before it runs the update.
  static Test_Result *test_initializer() {
    Model m = Model();

    Initializer::initialize(m);

    m.api.receive_market = Null_API::receive;
    m.api.receive_positions = Position_Stub::receive;
    m.api.update = Position_Stub::update;

    string out = StringFormat("%s %s", describe(m), m.requirement.prefix);

    return Test::assert(out, "FTFTT NA G", "test_initializer");
  }

  // Initializer clears the task results, so the first round compares with
  // UNDEFINED results.
  static Test_Result *test_initializer_task_result() {
    Model m = Model();

    m.task_result.indicate = FAIL;
    m.task_result.calculate = SUCCESS;
    m.task_result.produce = FAIL;
    m.task_result.validate = NA;
    m.task_result.map = SUCCESS;
    m.task_result.send = SKIPPED;
    m.task_result.update = SKIPPED;
    m.task_result.print = SUCCESS;

    Initializer::initialize(m);

    return Test::assert(m.task_result.indicate == UNDEFINED &&
                            m.task_result.calculate == UNDEFINED &&
                            m.task_result.produce == UNDEFINED &&
                            m.task_result.validate == UNDEFINED &&
                            m.task_result.map == UNDEFINED &&
                            m.task_result.send == UNDEFINED &&
                            m.task_result.update == UNDEFINED &&
                            m.task_result.print == UNDEFINED,
                        true, "test_initializer_task_result");
  }

  static Test_Result *test_initializer_indicate() {
    Model m = Model();

    Initializer::initialize(m);

    string out = StringFormat("%s %s %s", run_indicate(m),
                              EnumToString(m.indication.trend_candle),
                              EnumToString(m.indication.trend_ma));

    return assert_text(out, "- UNDEFINED UNDEFINED",
                       "test_initializer_indicate");
  }

  static Test_Result *test_camarilla_prefix_after_initializer() {
    Model m = Model();

    Initializer::initialize(m);
    Camarilla::configure(m);

    return Test::assert(m.requirement.prefix, Defaults::CAMARILLA_PREFIX,
                        "test_camarilla_prefix_after_initializer");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_grid,
                                     test_grid_angle,
                                     test_grid_light,
                                     test_grid_linear,
                                     test_grid_percent,
                                     test_grid_substitution,
                                     test_grid_trend,
                                     test_camarilla,
                                     test_grid_linear_update_exits,
                                     test_calculate,
                                     test_grid_linear_calculate_min,
                                     test_grid_linear_calculate_atr,
                                     test_grid_trend_update_values,
                                     test_grid_substitution_update_values,
                                     test_grid_percent_update_order_type,
                                     test_strategy_update_skips_same_count,
                                     test_grid_trend_update_same_count,
                                     test_strategy_update_filters_prefix,
                                     test_indicate,
                                     test_configure_replaces_indicate,
                                     test_grid_round_reads_no_history,
                                     test_configure_replaces_update,
                                     test_initializer,
                                     test_initializer_indicate,
                                     test_initializer_task_result,
                                     test_camarilla_prefix_after_initializer};

    return Test::run(tests, Test_Config("Strategy Configure Test", detail));
  }
};
