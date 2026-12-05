#include <Model\Model.mqh>

// Runs the tasks of one round in order. A failed indicate or calculate task
// skips every later task but print. A failed produce, validate, map or send
// task skips the later of these four tasks, and update still runs. A task that
// is not set stays UNDEFINED unless it is skipped.
class Task_Runner {
protected:
  // The first failed task of the round, before print, or "" when none failed.
  static string first_fail(const Task_Result_Model &in) {
    if (FAIL == in.indicate)
      return "indicate";

    if (FAIL == in.calculate)
      return "calculate";

    if (FAIL == in.produce)
      return "produce";

    if (FAIL == in.validate)
      return "validate";

    if (FAIL == in.map)
      return "map";

    if (FAIL == in.send)
      return "send";

    if (FAIL == in.update)
      return "update";

    return "";
  }

  static void add_skipped(string &io, const ENUM_RESULT in, const string name) {
    if (SKIPPED != in)
      return;

    io += ("" == io ? "" : ", ") + name;
  }

  static string skipped(const Task_Result_Model &in) {
    string out = "";

    add_skipped(out, in.calculate, "calculate");
    add_skipped(out, in.produce, "produce");
    add_skipped(out, in.validate, "validate");
    add_skipped(out, in.map, "map");
    add_skipped(out, in.send, "send");
    add_skipped(out, in.update, "update");

    return "" == out ? "none" : out;
  }

  // The log line for the round: when the round fails at another task than
  // the previous round, and when it runs without a failure after a failed
  // round. Otherwise "".
  static string message(const Task_Result_Model &previous,
                        const Task_Result_Model &current) {
    string p = first_fail(previous);
    string c = first_fail(current);

    if ("" != c && c != p)
      return StringFormat("Round failed at %s, skipped %s", c,
                          skipped(current));

    if ("" == c && "" != p)
      return StringFormat("Round ran without a failure after failing at %s", p);

    return "";
  }

  // Whether the task runs. A task that does not run gets its result here:
  // SKIPPED after a stop, otherwise UNDEFINED when the task is not set.
  static bool runs(ENUM_RESULT &out, const bool stop, const bool set) {
    if (!stop && set)
      return true;

    out = stop ? SKIPPED : UNDEFINED;
    return false;
  }

public:
  static void run(Model &io) {
    API_Service_Result_Model as[];
    Order_Model os[];
    MqlTradeRequest rs[];
    Validation_Model vs[];
    Task_Result_Model previous = io.task_result;

    if (runs(io.task_result.indicate, false, NULL != io.task.indicate))
      io.task_result.indicate = io.task.indicate(io);

    bool stop = FAIL == io.task_result.indicate;

    if (runs(io.task_result.calculate, stop, NULL != io.task.calculate))
      io.task_result.calculate = io.task.calculate(io);

    stop = stop || FAIL == io.task_result.calculate;

    bool stop_order = stop;

    if (runs(io.task_result.produce, stop_order, NULL != io.task.produce))
      io.task_result.produce = io.task.produce(os, io);

    stop_order = stop_order || FAIL == io.task_result.produce;

    if (runs(io.task_result.validate, stop_order, NULL != io.task.validate))
      io.task_result.validate = io.task.validate(vs, os, io);

    stop_order = stop_order || FAIL == io.task_result.validate;

    if (runs(io.task_result.map, stop_order, NULL != io.task.map))
      io.task_result.map = io.task.map(rs, os, io.callback.map);

    stop_order = stop_order || FAIL == io.task_result.map;

    if (runs(io.task_result.send, stop_order, NULL != io.task.send))
      io.task_result.send = io.task.send(as, rs, io.api.send);

    if (runs(io.task_result.update, stop, NULL != io.task.update))
      io.task_result.update = io.task.update(io);

    string m = message(previous, io.task_result);

    if ("" != m)
      Print(m);

    if (runs(io.task_result.print, false, NULL != io.task.print))
      io.task_result.print = io.task.print(as, os, vs, io);
  }
};
