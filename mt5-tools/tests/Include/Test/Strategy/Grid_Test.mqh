#include <Engine\Null_API.mqh>
#include <Grid_Strategy\Grid.mqh>
#include <Grid_Strategy\Grid_Percent.mqh>
#include <Grid_Strategy\Grid_Trend.mqh>
#include <String\String.mqh>
#include <Test\Test.mqh>

class Grid_Test {
private:
  typedef ENUM_RESULT (*Produce)(Order_Model &[], const Model &);

  // Writes a price only for the symbol the model holds, as the terminal
  // reads the price of market.symbol.
  class Market_Stub : Null_API {
  public:
    static void receive(Market_Model &io) {
      io.price = io.symbol == "XAUUSD" ? 4523.0 : 0.0;
    }
  };

  static Model init_model() {
    Model out = Model();

    out.api.receive_market = Null_API::receive;

    // clang-format off
    out.calculation.expiry = D'2100-12-31';
    // clang-format on
    out.calculation.gap_a = 5.0;
    out.calculation.exit_distance = 10;
    out.calculation.volume = 0.1;
    out.calculation.count = 5;

    out.market.price = 4500.0;

    out.requirement.prefix = "G";

    return out;
  }

  static string join(const Order_Model &ins[]) {
    string out = "";

    for (int i = 0; i < ArraySize(ins); i++) {
      if (i > 0)
        out += ",";

      out += StringFormat("%s|%s|%.2f|%.3f|%.3f|%.3f|%s", ins[i].name,
                          ins[i].symbol, ins[i].volume, ins[i].price_open,
                          ins[i].price_exit, ins[i].price_stop,
                          TimeToString(ins[i].expiry, TIME_DATE));
    }

    return out;
  }

  static Model init_values() {
    Model out = init_model();

    out.calculation.symbol = "XAUUSD";
    out.calculation.gap_a = 5.0;
    out.calculation.gap_d = 2.0;
    out.calculation.exit_distance = 10.0;
    out.calculation.count = 3;
    out.requirement.price_min = 4400.0;

    return out;
  }

  static Test_Result *assert_text(const string actual, const string expect,
                                  const string name) {
    if (actual != expect)
      PrintFormat("%s: actual \"%s\", expected \"%s\"", name, actual, expect);

    return Test::assert(actual, expect, name);
  }

protected:
  // Entries go down by gap_a (5) from the price, exits go down by gap_d (2)
  // from the price + exit_distance (10). Grid sets no stop.
  static Test_Result *test_produce_values() {
    Order_Model os[];
    Model m = init_values();

    Grid::produce(os, m);

    return assert_text(
        join(os),
        "G 4500.000|XAUUSD|0.10|4500.000|4510.000|0.000|2100.12.31,"
        "G 4495.000|XAUUSD|0.10|4495.000|4508.000|0.000|2100.12.31,"
        "G 4490.000|XAUUSD|0.10|4490.000|4506.000|0.000|2100.12.31",
        "test_produce_values");
  }

  // Grid_Trend lays the same grid with the stop at requirement.price_min.
  static Test_Result *test_produce_trend_values() {
    Order_Model os[];
    Model m = init_values();

    Grid_Trend::produce(os, m);

    return assert_text(
        join(os),
        "G 4500.000|XAUUSD|0.10|4500.000|4510.000|4400.000|2100.12.31,"
        "G 4495.000|XAUUSD|0.10|4495.000|4508.000|4400.000|2100.12.31,"
        "G 4490.000|XAUUSD|0.10|4490.000|4506.000|4400.000|2100.12.31",
        "test_produce_trend_values");
  }

  // Grid_Percent sets the exit and the stop at a percentage of the entry:
  // BUY exits at +2% and stops at -1%, SELL exits at -2% and stops at +1%.
  static Test_Result *test_produce_percent_values() {
    Order_Model os1[];
    Order_Model os2[];
    Model m1 = init_values();
    Model m2 = init_values();

    m1.calculation.order_type = BUY;
    m2.calculation.order_type = SELL;

    Grid_Percent::produce(os1, m1);
    Grid_Percent::produce(os2, m2);

    return assert_text(
        join(os1) + " " + join(os2),
        "G 4500.000|XAUUSD|0.10|4500.000|4590.000|4455.000|2100.12.31,"
        "G 4495.000|XAUUSD|0.10|4495.000|4584.900|4450.050|2100.12.31,"
        "G 4490.000|XAUUSD|0.10|4490.000|4579.800|4445.100|2100.12.31 "
        "G 4500.000|XAUUSD|0.10|4500.000|4410.000|4545.000|2100.12.31,"
        "G 4495.000|XAUUSD|0.10|4495.000|4405.100|4539.950|2100.12.31,"
        "G 4490.000|XAUUSD|0.10|4490.000|4400.200|4534.900|2100.12.31",
        "test_produce_percent_values");
  }

  // Each produce lays the grid from the price it receives (4523 gives the
  // first entry 4520 with gap_a 5) and leaves the model's market as it was.
  static Test_Result *test_produce_reads_price_from_receive() {
    Produce ps[] = {Grid::produce, Grid_Percent::produce, Grid_Trend::produce};

    string out = "";

    for (int i = 0; i < ArraySize(ps); i++) {
      Order_Model os[];
      Model m = init_values();

      m.api.receive_market = Market_Stub::receive;
      m.calculation.order_type = BUY;
      m.market.symbol = "XAUUSD";

      ps[i](os, m);

      if (i > 0)
        out += " ";

      out += StringFormat("%.1f/%.1f", os[0].price_open, m.market.price);
    }

    return assert_text(out, "4520.0/4500.0 4520.0/4500.0 4520.0/4500.0",
                       "test_produce_reads_price_from_receive");
  }

  static Test_Result *test_produce_count_5() {
    Order_Model os[];
    Model m = init_model();

    Grid::produce(os, m);

    return Test::assert(ArraySize(os), 5, "test_produce_count_5");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {
        test_produce_count_5, test_produce_values, test_produce_trend_values,
        test_produce_percent_values, test_produce_reads_price_from_receive};

    return Test::run(tests, Test_Config("Grid Test", detail));
  }
};
