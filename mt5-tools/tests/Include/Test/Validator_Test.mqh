#include <Engine\Validator.mqh>
#include <String\String.mqh>
#include <Test\Test.mqh>

// The market price the stub returns and the number of market reads. init sets
// both for each test.
double validator_stub_price;
int validator_stub_market_calls;

class Validator_Test : Validator {
private:
  class Validation_Stub {
  public:
    static void receive(Order_Model &outs[]) {
      int count = 2;

      ArrayResize(outs, count);

      outs[0] = Order_Model();
      outs[0].name = "T 4500.0";

      outs[1] = Order_Model();
      outs[1].name = "T 4499.0";
    }

    static void receive(Position_Model &outs[]) {
      int count = 2;

      ArrayResize(outs, count);

      outs[0] = Position_Model();
      outs[0].name = "T 4300.0";

      outs[1] = Position_Model();
      outs[1].name = "T 4299.0";
    }

    static void receive(Market_Model &io) {
      validator_stub_market_calls++;
      io.price = validator_stub_price;
    }

    static bool is_valid_false(const Validation_Model &in) { return false; }

    static bool is_valid_true(const Validation_Model &in) { return true; }
  };

  static API_Service_Model init_am() {
    API_Service_Model out = {};

    out.receive_orders = Validation_Stub::receive;
    out.receive_positions = Validation_Stub::receive;
    out.receive_market = Validation_Stub::receive;

    return out;
  }

  static Calculation_Model init_cm() {
    Calculation_Model out = {};

    return out;
  }

  static Order_Model init_om() {
    Order_Model out = {};

    return out;
  }

  static Requirement_Model init_rm() {
    Requirement_Model out = {};

    return out;
  }

  static Indication_Model init_im() {
    Indication_Model out = {};

    return out;
  }

  static Validation_Model init_vm() {
    Validation_Model out = {};

    return out;
  }

  static Model init() {
    Model out = Model();

    validator_stub_price = 4500.0;
    validator_stub_market_calls = 0;

    out.api = init_am();
    out.calculation = init_cm();
    out.indication = init_im();
    out.order = init_om();
    out.requirement = init_rm();
    out.validation = init_vm();

    return out;
  }

  static void produce(Order_Model &outs[], const int count) {
    ArrayResize(outs, count);

    for (int i = 0; i < count; i++)
      outs[i] = Order_Model();
  }

protected:
  static Test_Result *test_validate_cb_false() {
    Model m = init();
    m.callback.is_valid = Validation_Stub::is_valid_false;

    Validator::validate(m);

    return Test::assert(m.order.valid, false, "test_validate_cb_false");
  }

  static Test_Result *test_validate_cb_true() {
    Model m = init();
    m.callback.is_valid = Validation_Stub::is_valid_true;

    Validator::validate(m);

    return Test::assert(m.order.valid, true, "test_validate_cb_true");
  }

  static Test_Result *test_validate_orders_false() {
    Order_Model os[];
    Validation_Model vs[];

    Model m = init();
    m.callback.is_valid = Validation_Stub::is_valid_false;

    produce(os, 1000);

    ENUM_RESULT r = Validator::validate(vs, os, m);

    return Test::assert(r == SUCCESS && os[999].valid == false, true,
                        "test_validate_orders_false");
  }

  static Test_Result *test_validate_orders_true() {
    Validation_Model vs[];
    Order_Model os[];
    Model m = init();
    m.callback.is_valid = Validation_Stub::is_valid_true;

    produce(os, 1000);

    ENUM_RESULT r = Validator::validate(vs, os, m);

    return Test::assert(r == SUCCESS && os[999].valid == true, true,
                        "test_validate_orders_true");
  }

  static Test_Result *test_validate_orders_read_price_once() {
    Order_Model os[];
    Validation_Model vs[];
    Model m = init();
    m.callback.is_valid = Validation_Stub::is_valid_true;
    m.market.price = 0.0;

    produce(os, 3);

    ENUM_RESULT r = Validator::validate(vs, os, m);

    return Test::assert(r == SUCCESS && validator_stub_market_calls == 1 &&
                            m.market.price == 4500.0 && ArraySize(vs) == 3,
                        true, "test_validate_orders_read_price_once");
  }

  static Test_Result *test_validate_no_orders_no_read() {
    Order_Model os[];
    Validation_Model vs[];
    Model m = init();

    ENUM_RESULT r = Validator::validate(vs, os, m);

    return Test::assert(r == SUCCESS && validator_stub_market_calls == 0 &&
                            ArraySize(vs) == 0,
                        true, "test_validate_no_orders_no_read");
  }

  static Test_Result *test_validate_orders_price_zero_fail() {
    Order_Model os[];
    Validation_Model vs[];
    Model m = init();
    m.callback.is_valid = Validation_Stub::is_valid_true;
    validator_stub_price = 0.0;

    produce(os, 3);

    for (int i = 0; i < 3; i++)
      os[i].valid = false;

    ENUM_RESULT r = Validator::validate(vs, os, m);

    return Test::assert(r == FAIL && ArraySize(vs) == 0 && os[0].valid == false,
                        true, "test_validate_orders_price_zero_fail");
  }

  static Test_Result *test_validate_cost_fail() {
    Model m = init();
    m.calculation.gap_a = 1.0;
    m.calculation.volume = 0.01;
    m.calculation.count = 1000;
    m.requirement.cost_max = 4500.0;

    return Test::assert(Validator::validate_cost(m), FAIL,
                        "test_validate_cost_fail");
  }

  static Test_Result *test_validate_cost_success() {
    Model m = init();
    m.calculation.gap_a = 1.0;
    m.calculation.volume = 0.01;
    m.calculation.count = 1000;
    m.requirement.cost_max = 5000.0;

    return Test::assert(Validator::validate_cost(m), SUCCESS,
                        "test_validate_cost_success");
  }

  static Test_Result *test_validate_cost_undefined() {
    Model m = init();

    return Test::assert(Validator::validate_cost(m), UNDEFINED,
                        "test_validate_cost_undefined");
  }

  static Test_Result *test_validate_name_fail() {
    Model m = init();
    m.requirement.prefix = "";

    return Test::assert(Validator::validate_name(m), FAIL,
                        "test_validate_name_fail");
  }

  static Test_Result *test_validate_name_other_prefix_fail() {
    Model m = init();
    m.requirement.prefix = "X";
    m.order.name = "T 4300.0";

    return Test::assert(Validator::validate_name(m), FAIL,
                        "test_validate_name_other_prefix_fail");
  }

  static Test_Result *test_validate_name_success() {
    Model m = init();
    m.requirement.prefix = "T";
    m.order.name = "T 4300.0";

    return Test::assert(Validator::validate_name(m), SUCCESS,
                        "test_validate_name_success");
  }

  static Test_Result *test_validate_order_existence_fail() {
    Model m = init();
    m.order.name = "T 4499.0";

    return Test::assert(Validator::validate_order_existence(m), FAIL,
                        "test_validate_order_existence_fail");
  }

  static Test_Result *test_validate_order_existence_success() {
    Model m = init();
    m.order.name = "T 4300.0";

    return Test::assert(Validator::validate_order_existence(m), SUCCESS,
                        "test_validate_order_existence_success");
  }

  static Test_Result *test_validate_position_existence_fail() {
    Model m = init();
    m.order.name = "T 4300.0";

    return Test::assert(Validator::validate_position_existence(m), FAIL,
                        "test_validate_position_existence_fail");
  }

  static Test_Result *test_validate_position_existence_success() {
    Model m = init();
    m.order.name = "T 4298.0";

    return Test::assert(Validator::validate_position_existence(m), SUCCESS,
                        "test_validate_position_existence_success");
  }

  static Test_Result *test_validate_price_open_with_max_fail() {
    Model m = init();
    m.requirement.price_max = 4000.0;
    m.order.price_open = 4000.1;

    return Test::assert(Validator::validate_price_open_with_max(m), FAIL,
                        "test_validate_price_open_with_max_fail");
  }

  static Test_Result *test_validate_price_open_with_max_success() {
    Model m = init();
    m.requirement.price_max = 4000.0;
    m.order.price_open = 4000.0;

    return Test::assert(Validator::validate_price_open_with_max(m), SUCCESS,
                        "test_validate_price_open_with_max_success");
  }

  static Test_Result *test_validate_price_open_with_max_undefined() {
    Model m = init();
    m.order.price_open = 4000.0;

    return Test::assert(Validator::validate_price_open_with_max(m), UNDEFINED,
                        "test_validate_price_open_with_max_success");
  }

  static Test_Result *test_validate_price_open_with_min_fail() {
    Model m = init();
    m.requirement.price_min = 4000.1;
    m.order.price_open = 4000.0;

    return Test::assert(Validator::validate_price_open_with_min(m), FAIL,
                        "test_validate_price_open_with_min_fail");
  }

  static Test_Result *test_validate_price_open_with_min_success() {
    Model m = init();
    m.requirement.price_min = 4000.0;
    m.order.price_open = 4000.1;

    return Test::assert(Validator::validate_price_open_with_min(m), SUCCESS,
                        "test_validate_price_open_with_min_success");
  }

  static Test_Result *test_validate_price_open_with_min_undefined() {
    Model m = init();
    m.order.price_open = 4000.0;

    return Test::assert(Validator::validate_price_open_with_min(m), UNDEFINED,
                        "test_validate_price_open_with_min_undefined");
  }

  static Test_Result *test_validate_price_open_with_market_fail() {
    Model m = init();
    m.market.price = 4500.1;
    m.order.price_open = 4500.1;

    return Test::assert(Validator::validate_price_open_with_market(m), FAIL,
                        "test_validate_price_open_with_market_fail");
  }

  static Test_Result *test_validate_price_open_with_market_success() {
    Model m = init();
    m.market.price = 4500.2;
    m.order.price_open = 4500.1;

    return Test::assert(Validator::validate_price_open_with_market(m), SUCCESS,
                        "test_validate_price_open_with_market_success");
  }

  static Test_Result *test_validate_price_open_with_market_sell_fail() {
    Model m = init();
    m.calculation.order_type = SELL;
    m.market.price = 4500.0;
    m.order.price_open = 4499.9;

    return Test::assert(Validator::validate_price_open_with_market(m), FAIL,
                        "test_validate_price_open_with_market_sell_fail");
  }

  static Test_Result *test_validate_price_open_with_market_sell_equal_fail() {
    Model m = init();
    m.calculation.order_type = SELL;
    m.market.price = 4500.0;
    m.order.price_open = 4500.0;

    return Test::assert(Validator::validate_price_open_with_market(m), FAIL,
                        "test_validate_price_open_with_market_sell_equal_fail");
  }

  static Test_Result *test_validate_price_open_with_market_sell_success() {
    Model m = init();
    m.calculation.order_type = SELL;
    m.market.price = 4500.0;
    m.order.price_open = 4500.1;

    return Test::assert(Validator::validate_price_open_with_market(m), SUCCESS,
                        "test_validate_price_open_with_market_sell_success");
  }

  // The stub has two orders and two positions whose names start with "T".
  static ENUM_RESULT run_position_count(const string prefix, const int max) {
    Model m = init();
    m.requirement.prefix = prefix;
    m.requirement.position_count_max = max;

    return Validator::validate_position_count_max(m);
  }

  static Test_Result *test_validate_position_count_max_success() {
    return Test::assert(run_position_count("T", 5), SUCCESS,
                        "test_validate_position_count_max_success");
  }

  static Test_Result *test_validate_position_count_max_fail() {
    return Test::assert(run_position_count("T", 4), FAIL,
                        "test_validate_position_count_max_fail");
  }

  static Test_Result *test_validate_position_count_max_other_prefix() {
    return Test::assert(run_position_count("X", 1), SUCCESS,
                        "test_validate_position_count_max_other_prefix");
  }

  static Test_Result *test_validate_position_count_max_undefined() {
    return Test::assert(run_position_count("T", 0), UNDEFINED,
                        "test_validate_position_count_max_undefined");
  }

  static Test_Result *test_validate_volume_with_max_fail() {
    Model m = init();
    m.requirement.volume_max = 0.5;
    m.order.volume = 0.51;

    return Test::assert(Validator::validate_volume_with_max(m), FAIL,
                        "test_validate_volume_with_max_fail");
  }

  static Test_Result *test_validate_volume_with_max_success() {
    Model m = init();
    m.requirement.volume_max = 0.5;
    m.order.volume = 0.5;

    return Test::assert(Validator::validate_volume_with_max(m), SUCCESS,
                        "test_validate_volume_with_max_success");
  }

  static Test_Result *test_validate_volume_with_max_undefined() {
    Model m = init();

    return Test::assert(Validator::validate_volume_with_max(m), UNDEFINED,
                        "test_validate_volume_with_max_undefined");
  }

  static Test_Result *test_validate_volume_with_min_fail() {
    Model m = init();
    m.requirement.volume_min = 0.51;
    m.order.volume = 0.5;

    return Test::assert(Validator::validate_volume_with_min(m), FAIL,
                        "test_validate_volume_with_min_fail");
  }

  static Test_Result *test_validate_volume_with_min_success() {
    Model m = init();
    m.requirement.volume_min = 0.5;
    m.order.volume = 0.5;

    return Test::assert(Validator::validate_volume_with_min(m), SUCCESS,
                        "test_validate_volume_with_min_success");
  }

  static Test_Result *test_validate_volume_with_min_undefined() {
    Model m = init();

    return Test::assert(Validator::validate_volume_with_min(m), UNDEFINED,
                        "test_validate_volume_with_min_undefined");
  }

  static Test_Result *test_validate_trend_undefined() {
    Model m = init();
    m.callback.is_valid = Validation_Stub::is_valid_true;

    Validator::validate(m);

    return Test::assert(m.validation.trend_candle == UNDEFINED &&
                            m.validation.trend_ma == UNDEFINED,
                        true, "test_validate_trend_undefined");
  }

  static Test_Result *test_validate_trend_copied() {
    Model m = init();
    m.callback.is_valid = Validation_Stub::is_valid_true;
    m.indication.trend_candle = SUCCESS;
    m.indication.trend_ma = FAIL;

    Validator::validate(m);

    return Test::assert(m.validation.trend_candle == SUCCESS &&
                            m.validation.trend_ma == FAIL,
                        true, "test_validate_trend_copied");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {
        test_validate_cb_false,
        test_validate_cb_true,

        test_validate_orders_false,
        test_validate_orders_true,
        test_validate_orders_read_price_once,
        test_validate_no_orders_no_read,
        test_validate_orders_price_zero_fail,

        test_validate_cost_fail,
        test_validate_cost_success,
        test_validate_cost_undefined,

        test_validate_name_fail,
        test_validate_name_other_prefix_fail,
        test_validate_name_success,

        test_validate_order_existence_fail,
        test_validate_order_existence_success,

        test_validate_position_existence_fail,
        test_validate_position_existence_success,

        test_validate_price_open_with_max_fail,
        test_validate_price_open_with_max_success,
        test_validate_price_open_with_max_undefined,

        test_validate_price_open_with_min_fail,
        test_validate_price_open_with_min_success,
        test_validate_price_open_with_min_undefined,

        test_validate_price_open_with_market_fail,
        test_validate_price_open_with_market_success,
        test_validate_price_open_with_market_sell_fail,
        test_validate_price_open_with_market_sell_equal_fail,
        test_validate_price_open_with_market_sell_success,

        test_validate_position_count_max_success,
        test_validate_position_count_max_fail,
        test_validate_position_count_max_other_prefix,
        test_validate_position_count_max_undefined,

        test_validate_trend_undefined,
        test_validate_trend_copied,

        test_validate_volume_with_max_fail,
        test_validate_volume_with_max_success,
        test_validate_volume_with_max_undefined,

        test_validate_volume_with_min_fail,
        test_validate_volume_with_min_success,
        test_validate_volume_with_min_undefined};

    return Test::run(tests, Test_Config("Validation Test", detail));
  }
};
