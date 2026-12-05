#include <Test\Test.mqh>
#include <Trading_Panel\Break_Even.mqh>

class Break_Even_Test {
private:
  static Position buy() {
    Position out = {};

    out.type = POSITION_TYPE_BUY;
    out.price_open = 4500.0;
    out.price_exit = 4600.0;
    out.price_stop = 0.0;

    return out;
  }

  static Position sell() {
    Position out = {};

    out.type = POSITION_TYPE_SELL;
    out.price_open = 4500.0;
    out.price_exit = 4400.0;
    out.price_stop = 4550.0;

    return out;
  }

protected:
  static Test_Result *test_trigger_buy() {
    return Test::assert_near(Break_Even::trigger(buy(), 0.5), 4550.0, 1e-9,
                             "test_trigger_buy");
  }

  static Test_Result *test_trigger_sell() {
    return Test::assert_near(Break_Even::trigger(sell(), 0.5), 4450.0, 1e-9,
                             "test_trigger_sell");
  }

  static Test_Result *test_is_due_buy_before_trigger() {
    return Test::assert(Break_Even::is_due(buy(), 4549.0, 0.5), false,
                        "test_is_due_buy_before_trigger");
  }

  static Test_Result *test_is_due_buy_at_trigger() {
    return Test::assert(Break_Even::is_due(buy(), 4550.0, 0.5), true,
                        "test_is_due_buy_at_trigger");
  }

  static Test_Result *test_is_due_buy_stop_at_open() {
    Position p = buy();

    p.price_stop = p.price_open;

    return Test::assert(Break_Even::is_due(p, 4580.0, 0.5), false,
                        "test_is_due_buy_stop_at_open");
  }

  static Test_Result *test_is_due_buy_without_exit() {
    Position p = buy();

    p.price_exit = 0.0;

    return Test::assert(Break_Even::is_due(p, 4580.0, 0.5), false,
                        "test_is_due_buy_without_exit");
  }

  static Test_Result *test_is_due_sell_before_trigger() {
    return Test::assert(Break_Even::is_due(sell(), 4451.0, 0.5), false,
                        "test_is_due_sell_before_trigger");
  }

  static Test_Result *test_is_due_sell_at_trigger() {
    return Test::assert(Break_Even::is_due(sell(), 4450.0, 0.5), true,
                        "test_is_due_sell_at_trigger");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_trigger_buy,
                                     test_trigger_sell,

                                     test_is_due_buy_before_trigger,
                                     test_is_due_buy_at_trigger,
                                     test_is_due_buy_stop_at_open,
                                     test_is_due_buy_without_exit,

                                     test_is_due_sell_before_trigger,
                                     test_is_due_sell_at_trigger};

    return Test::run(tests, Test_Config("Break Even Test", detail));
  }
};
