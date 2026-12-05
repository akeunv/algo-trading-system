#include <Engine\Task_Runner.mqh>
#include <String\String.mqh>
#include <Test\Test.mqh>

// The task stubs return SUCCESS, or task_stub_value for the task numbered
// task_stub_step (1 indicate, 2 calculate, 3 produce, 4 validate, 5 map,
// 6 send, 7 update, 8 print; 0 none), and count the calls of each task.
int task_stub_step;
ENUM_RESULT task_stub_value;
int task_stub_calls[9];

class Task_Runner_Test : Task_Runner {
private:
  class Task_Stub {
  public:
    static ENUM_RESULT result(const int step) {
      task_stub_calls[step]++;

      return step == task_stub_step ? task_stub_value : SUCCESS;
    }

    static ENUM_RESULT calculate(Model &io) { return result(2); }

    static ENUM_RESULT indicate(Model &io) { return result(1); }

    static ENUM_RESULT produce(Order_Model &outs[], const Model &io) {
      return result(3);
    }

    static ENUM_RESULT map(MqlTradeRequest &outs[], const Order_Model &ins[],
                           const Callback_Model::CB_Transaction_Map) {
      return result(5);
    }

    static ENUM_RESULT send(API_Service_Result_Model &outs[],
                            const MqlTradeRequest &ins[],
                            const API_Service_Model::CB_API_Service_Send) {
      return result(6);
    }

    static ENUM_RESULT update(Model &io) { return result(7); }

    static ENUM_RESULT validate(Validation_Model &outs[], Order_Model &ios[],
                                Model &io) {
      return result(4);
    }

    static ENUM_RESULT print(const API_Service_Result_Model &ins1[],
                             const Order_Model &ins2[],
                             const Validation_Model &ins3[], const Model &in) {
      return result(8);
    }

    static void map(MqlTradeRequest &out, const Order_Model &in) {}

    static bool send(const MqlTradeRequest &in) { return true; }
  };

  static void reset(const int step, const ENUM_RESULT value) {
    task_stub_step = step;
    task_stub_value = value;
    ArrayInitialize(task_stub_calls, 0);
  }

  // A model with every task set to a stub.
  static Model init() {
    Model out = Model();
    Task_Result_Model r = {};

    out.task_result = r;
    out.task.indicate = Task_Stub::indicate;
    out.task.calculate = Task_Stub::calculate;
    out.task.produce = Task_Stub::produce;
    out.task.validate = Task_Stub::validate;
    out.task.map = Task_Stub::map;
    out.task.send = Task_Stub::send;
    out.task.update = Task_Stub::update;
    out.task.print = Task_Stub::print;

    return out;
  }

  static ENUM_RESULT result_of(const Task_Result_Model &in, const int step) {
    switch (step) {
    case 1:
      return in.indicate;
    case 2:
      return in.calculate;
    case 3:
      return in.produce;
    case 4:
      return in.validate;
    case 5:
      return in.map;
    case 6:
      return in.send;
    case 7:
      return in.update;
    }

    return in.print;
  }

  // The result of each step when the task numbered failed fails: the earlier
  // tasks succeed, a failed indicate or calculate skips every later task but
  // print, a failed produce, validate, map or send skips the later of these
  // four, and print always runs.
  static ENUM_RESULT expected(const int failed, const int step) {
    if (step < failed || step == 8)
      return SUCCESS;

    if (step == failed)
      return FAIL;

    if (failed == 0)
      return SUCCESS;

    if (failed <= 2 || step <= 6)
      return SKIPPED;

    return SUCCESS;
  }

  // Compares the result and the number of calls of each task.
  static Test_Result *check_fail_at(const int failed, const string name) {
    Model m = init();

    reset(failed, FAIL);

    Task_Runner::run(m);

    string out = "";

    for (int s = 1; s <= 8; s++) {
      ENUM_RESULT e = expected(failed, s);
      int c = e == SKIPPED ? 0 : 1;

      if (result_of(m.task_result, s) != e || task_stub_calls[s] != c)
        out += StringFormat("%d:%s/%d ", s,
                            EnumToString(result_of(m.task_result, s)),
                            task_stub_calls[s]);
    }

    if ("" != out)
      PrintFormat("%s: %s", name, out);

    return Test::assert(out, "", name);
  }

  static Test_Result *assert_text(const string actual, const string expect,
                                  const string name) {
    if (actual != expect)
      PrintFormat("%s: actual \"%s\", expected \"%s\"", name, actual, expect);

    return Test::assert(actual, expect, name);
  }

  static Task_Result_Model results(const ENUM_RESULT value) {
    Task_Result_Model out = {};

    out.indicate = value;
    out.calculate = value;
    out.produce = value;
    out.validate = value;
    out.map = value;
    out.send = value;
    out.update = value;
    out.print = value;

    return out;
  }

  static Task_Result_Model failed_at_indicate() {
    Task_Result_Model out = results(SKIPPED);

    out.indicate = FAIL;
    out.print = SUCCESS;

    return out;
  }

  static Task_Result_Model failed_at_produce() {
    Task_Result_Model out = results(SKIPPED);

    out.indicate = SUCCESS;
    out.calculate = SUCCESS;
    out.produce = FAIL;
    out.update = SUCCESS;
    out.print = SUCCESS;

    return out;
  }

protected:
  static Test_Result *test_run_calculate_success() {
    Model m = Model();
    m.calculation = Calculation_Model();
    m.task.calculate = Task_Stub::calculate;

    Task_Runner::run(m);

    return Test::assert(m.task_result.calculate, SUCCESS,
                        "test_run_calculate_success");
  }

  static Test_Result *test_run_calculate_undefined() {
    Model m = Model();

    Task_Runner::run(m);

    return Test::assert(m.task_result.calculate, UNDEFINED,
                        "test_run_calculate_undefined");
  }

  static Test_Result *test_run_indicate_success() {
    Model m = Model();
    m.calculation = Calculation_Model();
    m.task.indicate = Task_Stub::indicate;

    Task_Runner::run(m);

    return Test::assert(m.task_result.indicate, SUCCESS,
                        "test_run_indicate_success");
  }

  static Test_Result *test_run_indicate_undefined() {
    Model m = Model();

    Task_Runner::run(m);

    return Test::assert(m.task_result.indicate, UNDEFINED,
                        "test_run_indicate_undefined");
  }

  static Test_Result *test_run_map_success() {
    Model m = Model();
    m.callback.map = Task_Stub::map;
    m.task.map = Task_Stub::map;

    Task_Runner::run(m);

    return Test::assert(m.task_result.map, SUCCESS, "test_run_map_success");
  }

  static Test_Result *test_run_map_undefined() {
    Model m = Model();

    Task_Runner::run(m);

    return Test::assert(m.task_result.map, UNDEFINED, "test_run_map_undefined");
  }

  static Test_Result *test_run_produce_success() {
    Model m = Model();
    m.task.produce = Task_Stub::produce;

    Task_Runner::run(m);

    return Test::assert(m.task_result.produce, SUCCESS,
                        "test_run_produce_success");
  }

  static Test_Result *test_run_produce_undefined() {
    Model m = Model();

    Task_Runner::run(m);

    return Test::assert(m.task_result.produce, UNDEFINED,
                        "test_run_produce_undefined");
  }

  static Test_Result *test_run_send_success() {
    Model m = Model();
    m.api.send = Task_Stub::send;
    m.task.send = Task_Stub::send;

    Task_Runner::run(m);

    return Test::assert(m.task_result.send, SUCCESS, "test_run_send_success");
  }

  static Test_Result *test_run_send_undefined() {
    Model m = Model();

    Task_Runner::run(m);

    return Test::assert(m.task_result.send, UNDEFINED,
                        "test_run_send_undefined");
  }

  static Test_Result *test_run_update_success() {
    Model m = Model();
    m.api.send = Task_Stub::send;
    m.task.update = Task_Stub::update;

    Task_Runner::run(m);

    return Test::assert(m.task_result.update, SUCCESS,
                        "test_run_update_success");
  }

  static Test_Result *test_run_update_undefined() {
    Model m = Model();

    Task_Runner::run(m);

    return Test::assert(m.task_result.update, UNDEFINED,
                        "test_run_update_undefined");
  }

  static Test_Result *test_fail_at_indicate() {
    return check_fail_at(1, "test_fail_at_indicate");
  }

  static Test_Result *test_fail_at_calculate() {
    return check_fail_at(2, "test_fail_at_calculate");
  }

  static Test_Result *test_fail_at_produce() {
    return check_fail_at(3, "test_fail_at_produce");
  }

  static Test_Result *test_fail_at_validate() {
    return check_fail_at(4, "test_fail_at_validate");
  }

  static Test_Result *test_fail_at_map() {
    return check_fail_at(5, "test_fail_at_map");
  }

  static Test_Result *test_fail_at_send() {
    return check_fail_at(6, "test_fail_at_send");
  }

  static Test_Result *test_fail_at_update() {
    return check_fail_at(7, "test_fail_at_update");
  }

  static Test_Result *test_no_fail_runs_all() {
    return check_fail_at(0, "test_no_fail_runs_all");
  }

  // NA is not a failure: with NA from any task, every task runs once.
  static Test_Result *test_na_does_not_stop() {
    string out = "";

    for (int k = 1; k <= 7; k++) {
      Model m = init();

      reset(k, NA);

      Task_Runner::run(m);

      for (int s = 1; s <= 8; s++) {
        ENUM_RESULT e = s == k ? NA : SUCCESS;

        if (result_of(m.task_result, s) != e || task_stub_calls[s] != 1)
          out += StringFormat("%d-%d ", k, s);
      }
    }

    if ("" != out)
      PrintFormat("test_na_does_not_stop: %s", out);

    return Test::assert(out, "", "test_na_does_not_stop");
  }

  // A task that is not set is SKIPPED after a failure, UNDEFINED before it.
  static Test_Result *test_unset_tasks_around_fail() {
    Model m = init();
    m.task.indicate = NULL;
    m.task.produce = NULL;

    reset(2, FAIL);

    Task_Runner::run(m);

    return Test::assert(m.task_result.indicate == UNDEFINED &&
                            m.task_result.calculate == FAIL &&
                            m.task_result.produce == SKIPPED &&
                            m.task_result.update == SKIPPED &&
                            m.task_result.print == SUCCESS,
                        true, "test_unset_tasks_around_fail");
  }

  // The round after a failed round runs every task again.
  static Test_Result *test_next_round_runs_again() {
    Model m = init();

    reset(1, FAIL);
    Task_Runner::run(m);
    reset(0, FAIL);
    Task_Runner::run(m);

    return Test::assert(m.task_result.indicate == SUCCESS &&
                            m.task_result.send == SUCCESS &&
                            task_stub_calls[6] == 1,
                        true, "test_next_round_runs_again");
  }

  static Test_Result *test_message_first_fail() {
    return assert_text(
        Task_Runner::message(results(UNDEFINED), failed_at_indicate()),
        "Round failed at indicate, skipped calculate, produce, validate, "
        "map, send, update",
        "test_message_first_fail");
  }

  static Test_Result *test_message_same_fail() {
    return assert_text(
        Task_Runner::message(failed_at_indicate(), failed_at_indicate()), "",
        "test_message_same_fail");
  }

  static Test_Result *test_message_other_fail() {
    return assert_text(
        Task_Runner::message(failed_at_indicate(), failed_at_produce()),
        "Round failed at produce, skipped validate, map, send",
        "test_message_other_fail");
  }

  static Test_Result *test_message_fail_at_update() {
    Task_Result_Model r = results(SUCCESS);

    r.update = FAIL;

    return assert_text(Task_Runner::message(results(SUCCESS), r),
                       "Round failed at update, skipped none",
                       "test_message_fail_at_update");
  }

  static Test_Result *test_message_recovery() {
    return assert_text(
        Task_Runner::message(failed_at_produce(), results(SUCCESS)),
        "Round ran without a failure after failing at produce",
        "test_message_recovery");
  }

  // The first round compares with an empty result and logs nothing.
  static Test_Result *test_message_first_round() {
    return assert_text(
        Task_Runner::message(results(UNDEFINED), results(SUCCESS)), "",
        "test_message_first_round");
  }

  static Test_Result *test_message_no_fail() {
    return assert_text(Task_Runner::message(results(SUCCESS), results(SUCCESS)),
                       "", "test_message_no_fail");
  }

  static Test_Result *test_run_validate_success() {
    Model m = Model();
    m.task.validate = Task_Stub::validate;

    Task_Runner::run(m);

    return Test::assert(m.task_result.validate, SUCCESS,
                        "test_run_validate_success");
  }

  static Test_Result *test_run_validate_undefined() {
    Model m = Model();

    Task_Runner::run(m);

    return Test::assert(m.task_result.validate, UNDEFINED,
                        "test_run_validate_undefined");
  }

public:
  static Test_Result *run(bool detail = false) {
    reset(0, SUCCESS);

    Test_Result::Function tests[] = {
        test_run_calculate_success, test_run_calculate_undefined,

        test_run_indicate_success,  test_run_indicate_undefined,

        test_run_map_success,       test_run_map_undefined,

        test_run_produce_success,   test_run_produce_undefined,

        test_run_send_success,      test_run_send_undefined,

        test_run_update_success,    test_run_update_undefined,

        test_run_validate_success,  test_run_validate_undefined,

        test_fail_at_indicate,      test_fail_at_calculate,
        test_fail_at_produce,       test_fail_at_validate,
        test_fail_at_map,           test_fail_at_send,
        test_fail_at_update,        test_no_fail_runs_all,
        test_na_does_not_stop,      test_unset_tasks_around_fail,
        test_next_round_runs_again,

        test_message_first_fail,    test_message_same_fail,
        test_message_other_fail,    test_message_fail_at_update,
        test_message_recovery,      test_message_first_round,
        test_message_no_fail

    };

    return Test::run(tests, Test_Config("Task Runner Test", detail));
  }
};
