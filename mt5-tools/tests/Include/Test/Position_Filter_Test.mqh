#include <Engine\Null_API.mqh>
#include <Engine\Position_Filter.mqh>
#include <Engine\Position_Filter_Criterion.mqh>
#include <Test\Test.mqh>

class Position_Filter_Test : Position_Filter {
private:
  class Position_Stub : Null_API {
  public:
    static void receive(Position_Model &outs[]) { init(outs); }
  };

  class Market_Stub : Null_API {
  public:
    static void receive(Market_Model &io) { io.price = 4600.0; }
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

protected:
  static Test_Result *test_filter_by_is_in_profit_count() {
    Position_Model ps[];
    Model::Filter_Model::CB_Position_Filter_Criterion fs[] = {
        Position_Filter_Criterion::is_in_profit};

    Model m = Model();
    m.api.receive_market = Null_API::receive;
    m.market.price = 4510.0;

    Array::copy(m.filter.criteria, fs);
    init(ps);

    Position_Filter::filter(ps, m);

    return Test::assert(ArraySize(ps), 2, "test_filter_by_is_in_profit_count");
  }

  static Test_Result *test_filter_by_is_name_empty_count() {
    Position_Model ps[];
    Model::Filter_Model::CB_Position_Filter_Criterion fs[] = {
        Position_Filter_Criterion::is_name_empty};

    Model m = Model();
    m.api.receive_market = Null_API::receive;
    m.requirement.prefix = "T";

    Array::copy(m.filter.criteria, fs);
    init(ps);

    ps[1].name = "";

    Position_Filter::filter(ps, m);

    return Test::assert(ArraySize(ps), 1, "test_filter_by_is_name_empty_count");
  }

  static Test_Result *test_filter_by_is_prefix_count() {
    Position_Model ps[];
    Model::Filter_Model::CB_Position_Filter_Criterion fs[] = {
        Position_Filter_Criterion::is_prefix};

    Model m = Model();
    m.api.receive_market = Null_API::receive;
    m.requirement.prefix = "T";

    Array::copy(m.filter.criteria, fs);
    init(ps);

    ps[1].name = "X 4510.0";

    Position_Filter::filter(ps, m);

    return Test::assert(ArraySize(ps), 2, "test_filter_by_is_prefix_count");
  }

  static Test_Result *test_filter_by_is_profitable_count() {
    Position_Model ps[];
    Model::Filter_Model::CB_Position_Filter_Criterion fs[] = {
        Position_Filter_Criterion::is_profitable};

    Model m = Model();
    m.api.receive_market = Null_API::receive;
    m.market.price = 4691.0;
    m.requirement.exit_distance = 100.0;

    Array::copy(m.filter.criteria, fs);
    init(ps);

    Position_Filter::filter(ps, m);

    return Test::assert(ArraySize(ps), 2, "test_filter_by_is_profitable_count");
  }

  // filter compares with the market the model already holds (4510): two
  // positions opened below it. Reading the stub price (4600) would give
  // three.
  static Test_Result *test_filter_reads_no_market() {
    Position_Model ps[];
    Model::Filter_Model::CB_Position_Filter_Criterion fs[] = {
        Position_Filter_Criterion::is_in_profit};

    Model m = Model();
    m.api.receive_market = Market_Stub::receive;
    m.market.price = 4510.0;

    Array::copy(m.filter.criteria, fs);
    init(ps);

    Position_Filter::filter(ps, m);

    return Test::assert(ArraySize(ps), 2, "test_filter_reads_no_market");
  }

public:
  static Test_Result *run(const bool detail = false) {
    Test_Result::Function tests[] = {
        test_filter_by_is_in_profit_count, test_filter_by_is_name_empty_count,
        test_filter_by_is_prefix_count, test_filter_by_is_profitable_count,
        test_filter_reads_no_market};

    return Test::run(tests, Test_Config("Position Filter Test", detail));
  }
};
