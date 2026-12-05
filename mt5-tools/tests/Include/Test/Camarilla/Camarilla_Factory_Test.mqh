#include <Engine\API_Service_Receiver.mqh>
#include <Engine\Printer.mqh>
#include <Engine\Task_Runner.mqh>
#include <Engine\Transaction_Map.mqh>
#include <Engine\Transaction_Mapper.mqh>
#include <Grid_Strategy\Camarilla.mqh>
#include <String\String.mqh>
#include <Test\History_Stub.mqh>
#include <Test\Test.mqh>

// The number of trade requests the send stub received.
int camarilla_test_sent;
// The number of market reads the counting stub received.
int camarilla_test_market_reads;

class Camarilla_Factory_Test {
private:
  static void count_market(Market_Model &io) {
    camarilla_test_market_reads++;
    io.price = 4523.0;
  }

  static ENUM_RESULT count_send(API_Service_Result_Model &outs[],
                                const MqlTradeRequest &ins[],
                                const API_Service_Model::CB_API_Service_Send) {
    camarilla_test_sent += ArraySize(ins);

    return SUCCESS;
  }

  static void no_market(Market_Model &io) {}

  static ENUM_RESULT validate_all(Validation_Model &outs[], Order_Model &ios[],
                                  Model &io) {
    ArrayResize(outs, ArraySize(ios));

    for (int i = 0; i < ArraySize(ios); i++)
      ios[i].valid = true;

    return SUCCESS;
  }

  // Runs one Camarilla round on the stub history with the weekly candle, the
  // daily candle or both. Every order is valid, positions are not updated
  // and the printer prints the round.
  static Model run_round(const bool weekly, const bool daily) {
    Model m = init_stub();

    if (weekly)
      History_Stub::add(PERIOD_W1, 1, 990.0, 1020.0, 980.0, 1000.0);

    if (daily)
      History_Stub::add(PERIOD_D1, 1, 1995.0, 2010.0, 1990.0, 2000.0);

    Camarilla::configure(m);

    Task_Result_Model r = {};

    m.task_result = r;
    m.api.receive_market = no_market;
    m.callback.map = Transaction_Map::map_limit_buy;
    m.task.validate = validate_all;
    m.task.map = Transaction_Mapper::map;
    m.task.send = count_send;
    m.task.update = NULL;
    m.task.print = Printer::print;
    camarilla_test_sent = 0;

    Task_Runner::run(m);

    return m;
  }

  static void produce(Order_Model &outs[]) {
    Model m = Model();

    m.requirement.prefix = "C";
    m.calculation.symbol = _Symbol;
    m.api.receive_candles = API_Service_Receiver::receive;
    m.api.at = NULL;
    // clang-format off
    m.calculation.expiry = D'2100-12-31';
    // clang-format on
    m.calculation.volume = 0.2;

    Camarilla::produce(outs, m);
  }

  static string join_price_open(const Order_Model &ins[]) {
    string out = "";

    for (int i = 0; i < ArraySize(ins); i++) {
      if (i > 0)
        out += ",";

      out += DoubleToString(ins[i].price_open, 1);
    }

    return out;
  }

  static Model init_stub() {
    Model out = Model();

    out.requirement.prefix = "C";

    History_Stub::reset();
    History_Stub::connect(out.api);

    return out;
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_order_count,
                                     test_weekly_prefix,
                                     test_daily_prefix,
                                     test_volume,
                                     test_expiry,
                                     test_price_exit_unset,
                                     test_price_open_on_five,
                                     test_price_open_from_candles,
                                     test_names_and_symbol,
                                     test_produce_without_candles,
                                     test_produce_weekly_only,
                                     test_produce_daily_only,
                                     test_round_one_side_sends_nothing,
                                     test_round_both_sides_send_all,
                                     test_printer_orders_without_validations,
                                     test_printer_leaves_market};

    return Test::run(tests, Test_Config("Camarilla Factory Test", detail));
  }

  static Test_Result *test_order_count() {
    Order_Model os[];
    produce(os);

    return Test::assert(ArraySize(os), 4, "test_order_count");
  }

  static Test_Result *test_weekly_prefix() {
    Order_Model os[];
    produce(os);

    return Test::assert(StringFind(os[0].name, "CW ") == 0 &&
                            StringFind(os[1].name, "CW ") == 0,
                        true, "test_weekly_prefix");
  }

  static Test_Result *test_daily_prefix() {
    Order_Model os[];
    produce(os);

    return Test::assert(StringFind(os[2].name, "CD ") == 0 &&
                            StringFind(os[3].name, "CD ") == 0,
                        true, "test_daily_prefix");
  }

  static Test_Result *test_volume() {
    Order_Model os[];
    bool result = true;
    produce(os);

    for (int i = 0; i < ArraySize(os); i++)
      result = result && os[i].volume == 0.2;

    return Test::assert(result, true, "test_volume");
  }

  static Test_Result *test_expiry() {
    Order_Model os[];
    bool result = true;
    produce(os);

    for (int i = 0; i < ArraySize(os); i++)
      // clang-format off
      result = result && os[i].expiry == D'2100-12-31';
    // clang-format on

    return Test::assert(result, true, "test_expiry");
  }

  static Test_Result *test_price_exit_unset() {
    Order_Model os[];
    bool result = true;
    produce(os);

    for (int i = 0; i < ArraySize(os); i++)
      result = result && os[i].price_exit == 0.0;

    return Test::assert(result, true, "test_price_exit_unset");
  }

  static Test_Result *test_price_open_on_five() {
    Order_Model os[];
    bool result = true;
    produce(os);

    for (int i = 0; i < ArraySize(os); i++)
      result = result && MathMod(os[i].price_open, 5.0) == 0.0;

    return Test::assert(result, true, "test_price_open_on_five");
  }

  // The weekly candle (close 1000, range 40) gives S3 989 and S4 978, the
  // daily candle (close 2000, range 20) gives S3 1994.5 and S4 1989. Each
  // price rises to the next multiple of 5.
  static Test_Result *test_price_open_from_candles() {
    Model m = init_stub();
    Order_Model os[];

    History_Stub::add(PERIOD_W1, 1, 990.0, 1020.0, 980.0, 1000.0);
    History_Stub::add(PERIOD_D1, 1, 1995.0, 2010.0, 1990.0, 2000.0);

    Camarilla::produce(os, m);

    return Test::assert(join_price_open(os), "990.0,980.0,1995.0,1990.0",
                        "test_price_open_from_candles");
  }

  // Each name is the prefix, the timeframe letter (added once) and the price.
  // Every order takes the symbol of the calculation.
  static Test_Result *test_names_and_symbol() {
    Model m = init_stub();
    Order_Model os[];

    m.calculation.symbol = "XAUUSD";

    History_Stub::add(PERIOD_W1, 1, 990.0, 1020.0, 980.0, 1000.0);
    History_Stub::add(PERIOD_D1, 1, 1995.0, 2010.0, 1990.0, 2000.0);

    Camarilla::produce(os, m);

    string out = "";

    for (int i = 0; i < ArraySize(os); i++)
      out += (i > 0 ? "," : "") + os[i].name + "|" + os[i].symbol;

    string expect = "CW 990.000|XAUUSD,CW 980.000|XAUUSD,"
                    "CD 1995.000|XAUUSD,CD 1990.000|XAUUSD";

    if (out != expect)
      PrintFormat("test_names_and_symbol: %s", out);

    return Test::assert(out, expect, "test_names_and_symbol");
  }

  static Test_Result *test_produce_without_candles() {
    Model m = init_stub();
    Order_Model os[];

    ENUM_RESULT r = Camarilla::produce(os, m);

    return Test::assert(r == FAIL && ArraySize(os) == 0, true,
                        "test_produce_without_candles");
  }

  // The weekly orders are not kept when the daily candle is missing.
  static Test_Result *test_produce_weekly_only() {
    Model m = init_stub();
    Order_Model os[];

    History_Stub::add(PERIOD_W1, 1, 990.0, 1020.0, 980.0, 1000.0);

    ENUM_RESULT r = Camarilla::produce(os, m);

    return Test::assert(r == FAIL && ArraySize(os) == 0, true,
                        "test_produce_weekly_only");
  }

  static Test_Result *test_produce_daily_only() {
    Model m = init_stub();
    Order_Model os[];

    History_Stub::add(PERIOD_D1, 1, 1995.0, 2010.0, 1990.0, 2000.0);

    ENUM_RESULT r = Camarilla::produce(os, m);

    return Test::assert(r == FAIL && ArraySize(os) == 0, true,
                        "test_produce_daily_only");
  }

  static Test_Result *test_round_one_side_sends_nothing() {
    Model m = run_round(true, false);

    return Test::assert(
        m.task_result.produce == FAIL && m.task_result.send == SKIPPED &&
            m.task_result.print == SUCCESS && camarilla_test_sent == 0,
        true, "test_round_one_side_sends_nothing");
  }

  // The printer prints orders without validations, as after a failed
  // validate task.
  static Test_Result *test_printer_orders_without_validations() {
    API_Service_Result_Model as[];
    Order_Model os[];
    Validation_Model vs[];
    Model m = init_stub();

    m.api.receive_market = no_market;
    ArrayResize(os, 2);

    for (int i = 0; i < 2; i++) {
      os[i] = Order_Model();
      os[i].name = "CD 1990.0";
      os[i].price_open = 1990.0;
      os[i].price_exit = 0.0;
      os[i].volume = 0.2;
      os[i].expiry = 0;
      os[i].valid = false;
    }

    return Test::assert(Printer::print(as, os, vs, m), SUCCESS,
                        "test_printer_orders_without_validations");
  }

  // The printer reads the market once for the time line and leaves the
  // model's market as it was.
  static Test_Result *test_printer_leaves_market() {
    API_Service_Result_Model as[];
    Order_Model os[];
    Validation_Model vs[];
    Model m = init_stub();

    camarilla_test_market_reads = 0;
    m.api.receive_market = count_market;
    m.market.price = 4500.0;

    Printer::print(as, os, vs, m);

    string out =
        StringFormat("%d %.1f", camarilla_test_market_reads, m.market.price);

    return Test::assert(out, "1 4500.0", "test_printer_leaves_market");
  }

  static Test_Result *test_round_both_sides_send_all() {
    Model m = run_round(true, true);

    return Test::assert(m.task_result.send == SUCCESS &&
                            camarilla_test_sent == 4,
                        true, "test_round_both_sides_send_all");
  }
};
