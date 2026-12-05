#include <Collection\Array.mqh>
#include <Simulation\Simulator.mqh>
#include <Test\Test.mqh>

datetime simulator_test_times[];
datetime simulator_test_produced[];

class Simulator_Test : Simulator {
private:
  class Simulation_Stub {
  public:
    static ENUM_RESULT indicate(Model &io) {
      int n = ArraySize(simulator_test_times);

      ArrayResize(simulator_test_times, n + 1);
      simulator_test_times[n] = io.api.at;

      return SUCCESS;
    }

    // Fails on the first candle, as when the history does not reach it.
    static ENUM_RESULT indicate_fail_first(Model &io) {
      // clang-format off
      return io.api.at == D'2026-01-15 10:00' ? FAIL : SUCCESS;
      // clang-format on
    }

    static ENUM_RESULT produce(Order_Model &outs[], const Model &in) {
      int n = ArraySize(simulator_test_produced);

      ArrayResize(simulator_test_produced, n + 1);
      simulator_test_produced[n] = in.api.at;

      return SUCCESS;
    }
  };

  static void init(Candle_Model &outs[]) {
    ArrayResize(outs, 3);

    for (int i = 0; i < 3; i++) {
      outs[i] = Candle_Model();
      // clang-format off
      outs[i].o.t = D'2026-01-15 10:00' + i * 60;
      // clang-format on
    }
  }

  static string join_minutes(const datetime &ins[]) {
    string out = "";

    for (int i = 0; i < ArraySize(ins); i++)
      out += TimeToString(ins[i], TIME_MINUTES) + " ";

    return out;
  }

  static void init(Order_Model &outs[]) {
    ArrayResize(outs, 2);

    outs[0] = Order_Model();
    outs[0].name = "T 4510.000";
    outs[0].price_open = 4510.0;
    outs[0].price_exit = 4810.0;
    outs[0].volume = 0.1;

    outs[1] = Order_Model();
    outs[1].name = "T 4500.000";
    outs[1].price_open = 4500.0;
    outs[1].price_exit = 4800.0;
    outs[1].volume = 0.1;
  }

  static void init(Position_Model &outs[]) {
    ArrayResize(outs, 2);

    outs[0] = Position_Model();
    outs[0].name = "T 4490.000";
    outs[0].price_open = 4490.0;
    outs[0].price_exit = 4790.0;
    outs[0].volume = 0.1;

    outs[1] = Position_Model();
    outs[1].name = "T 4480.000";
    outs[1].price_open = 4480.0;
    outs[1].price_exit = 4780.0;
    outs[1].volume = 0.1;
  }

  static void init(MqlTradeRequest &outs[]) {
    ArrayResize(outs, 2);

    outs[0] = MqlTradeRequest();
    outs[0].comment = "T 4490.000";
    outs[0].price = 4490.0;
    outs[0].tp = 4790.0;
    outs[0].volume = 0.1;

    outs[1] = MqlTradeRequest();
    outs[1].comment = "T 4480.000";
    outs[1].price = 4480.0;
    outs[1].tp = 4780.0;
    outs[1].volume = 0.1;
  }

protected:
  static Test_Result *test_calculate_unrealized() {
    Model m = Model();
    Simulation_Model s = {};
    m.market.price = 4489.0;

    init(Simulator::positions);

    Simulator::calculate_unrealized(s, m);

    return Test::assert(s.unrealized, 0.8, "test_calculate_unrealized");
  }

  static Test_Result *test_calculate_unrealized_low() {
    Model m = Model();
    Simulation_Model s = {};

    init(Simulator::positions);

    m.market.price = 4470.0;
    Simulator::calculate_unrealized(s, m);

    m.market.price = 4500.0;
    Simulator::calculate_unrealized(s, m);

    return Test::assert_near(s.unrealized_low, -3.0, 1e-9,
                             "test_calculate_unrealized_low");
  }

  static Test_Result *test_conclude_o_os_count() {
    Order_Model os[];
    Position_Model ps[];
    Candle_Model c = {};

    init(os);
    c.o.l = 4505.0;

    Simulator::conclude(os, ps, c);

    return Test::assert(ArraySize(os), 1, "test_conclude_o_os_count");
  }

  static Test_Result *test_conclude_o_ps_count() {
    Order_Model os[];
    Position_Model ps[];
    Candle_Model c = {};

    init(os);
    c.o.l = 4505.0;

    Simulator::conclude(os, ps, c);

    return Test::assert(ArraySize(ps), 1, "test_conclude_o_ps_count");
  }

  static Test_Result *test_conclude_o_both_filled() {
    Order_Model os[];
    Position_Model ps[];
    Candle_Model c = {};

    init(os);
    c.o.l = 4490.0;

    Simulator::conclude(os, ps, c);

    return Test::assert(ArraySize(os) == 0 && ArraySize(ps) == 2, true,
                        "test_conclude_o_both_filled");
  }

  static Test_Result *test_conclude_p_ps_count() {
    Position_Model ps[];
    Simulation_Model s = {};
    Candle_Model c = {};

    init(ps);
    c.o.h = 4780.0;

    Simulator::conclude(ps, s, c);

    return Test::assert(ArraySize(ps), 1, "test_conclude_p_ps_count");
  }

  static Test_Result *test_conclude_p_balance() {
    Position_Model ps[];
    Simulation_Model s = {};
    Candle_Model c = {};

    init(ps);
    s.balance = 0.0;
    c.o.h = 4780.0;

    Simulator::conclude(ps, s, c);

    return Test::assert(s.balance, 30.0, "test_conclude_p_balance");
  }

  static Test_Result *test_conclude_p_both_closed() {
    Position_Model ps[];
    Simulation_Model s = {};
    Candle_Model c = {};

    init(ps);
    s.balance = 0.0;
    c.o.h = 4790.0;

    Simulator::conclude(ps, s, c);

    return Test::assert(ArraySize(ps) == 0 && MathAbs(s.balance - 60.0) < 1e-9,
                        true, "test_conclude_p_both_closed");
  }

  static Test_Result *test_receive_os_count() {
    Order_Model os[];
    Model m = Model();

    init(Simulator::orders);
    Simulator::overwrite(m);

    m.api.receive_orders(os);

    return Test::assert(ArraySize(os), 2, "test_receive_os_count");
  }

  static Test_Result *test_receive_ps_count() {
    Position_Model ps[];
    Model m = Model();

    init(Simulator::positions);
    Simulator::overwrite(m);

    m.api.receive_positions(ps);

    return Test::assert(ArraySize(ps), 2, "test_receive_ps_count");
  }

  static Test_Result *test_send_os_count() {
    API_Service_Result_Model as[];
    MqlTradeRequest rs[];
    Model m = Model();

    init(rs);
    init(Simulator::orders);
    Simulator::overwrite(m);

    m.api.send(rs[0]);

    return Test::assert(ArraySize(Simulator::orders), 3,
                        "test_receive_os_count");
  }

  static Test_Result *test_set_position_count_total() {
    Model m = Model();
    Simulation_Model s = {};

    init(Simulator::positions);

    Simulator::set_count(s, m);

    return Test::assert(s.position_count_total, 2,
                        "test_set_position_count_total");
  }

  static Test_Result *test_set_position_count_losing() {
    Model m = Model();
    Simulation_Model s = {};
    m.market.price = 4485.0;

    init(Simulator::positions);

    Simulator::set_count(s, m);

    return Test::assert(s.position_count_losing, 1,
                        "test_set_position_count_losing");
  }

  static Test_Result *test_set_position_count_winning() {
    Model m = Model();
    Simulation_Model s = {};
    m.market.price = 4491.0;

    init(Simulator::positions);

    Simulator::set_count(s, m);

    return Test::assert(s.position_count_winning, 2,
                        "test_set_position_count_winning");
  }

  // simulate sets api.at to the time of each candle before the round and to
  // 0 after the last candle.
  static Test_Result *test_simulate_sets_reference_time() {
    Model m = Model();
    Simulation_Model s = {};
    Candle_Model cs[];

    ArrayFree(simulator_test_times);
    ArrayResize(cs, 3);

    for (int i = 0; i < 3; i++) {
      cs[i] = Candle_Model();
      // clang-format off
      cs[i].o.t = D'2026-01-15 10:00' + i * 60;
      // clang-format on
    }

    m.task.indicate = Simulation_Stub::indicate;
    s.interval_ms = 0;

    Simulator::simulate(m, s, cs);

    string out = "";

    for (int i = 0; i < ArraySize(simulator_test_times); i++)
      out += TimeToString(simulator_test_times[i], TIME_MINUTES) + " ";

    out += IntegerToString((long)m.api.at);

    return Test::assert(out, "10:00 10:01 10:02 0",
                        "test_simulate_sets_reference_time");
  }

  // A candle whose round fails at indicate produces no orders.
  static Test_Result *test_simulate_skips_failed_round() {
    Model m = Model();
    Simulation_Model s = {};
    Candle_Model cs[];
    Task_Result_Model r = {};

    ArrayFree(simulator_test_produced);
    init(cs);

    m.task_result = r;
    m.task.indicate = Simulation_Stub::indicate_fail_first;
    m.task.produce = Simulation_Stub::produce;
    s.interval_ms = 0;

    Simulator::simulate(m, s, cs);

    return Test::assert(join_minutes(simulator_test_produced), "10:01 10:02 ",
                        "test_simulate_skips_failed_round");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_calculate_unrealized,
                                     test_calculate_unrealized_low,

                                     test_conclude_o_os_count,
                                     test_conclude_o_ps_count,
                                     test_conclude_o_both_filled,
                                     test_conclude_p_ps_count,
                                     test_conclude_p_balance,
                                     test_conclude_p_both_closed,

                                     test_receive_os_count,
                                     test_receive_ps_count,
                                     test_send_os_count,

                                     test_set_position_count_total,
                                     test_set_position_count_losing,
                                     test_set_position_count_winning,

                                     test_simulate_sets_reference_time,
                                     test_simulate_skips_failed_round};

    return Test::run(tests, Test_Config("Simulator Test", detail));
  }
};
