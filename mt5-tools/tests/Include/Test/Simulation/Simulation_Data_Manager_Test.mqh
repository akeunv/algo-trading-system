#include <Simulation\Simulation_Data_Manager.mqh>
#include <Test\Test.mqh>

class Simulation_Data_Manager_Test : Simulation_Data_Manager {
protected:
  // The row keeps the inputs of the combination, the results, the total
  // position count in pos_t and the winning count in pos_w. The losing count
  // (2) is not stored.
  static Test_Result *test_sql_insert_values() {
    Model m = Model();
    Simulation_Model s = {};

    m.calculation.gap_a = 10.0;
    m.calculation.gap_d = 2.0;
    m.calculation.exit_distance = 99.0;
    m.requirement.exit_distance = 25.0;
    s.balance = 1.5;
    s.unrealized = -2.0;
    s.unrealized_low = -3.0;
    s.position_count_total = 5;
    s.position_count_losing = 2;
    s.position_count_winning = 3;

    string sql = Simulation_Data_Manager::sql_insert(m, s, "t");
    string expect = ", 10.0, 2.0, 25.0, 1.500, -2.000, -3.000, 5, 3);";
    int at = StringLen(sql) - StringLen(expect);
    bool result = at > 0 && StringSubstr(sql, at) == expect &&
                  StringFind(sql, "pos_t, pos_w)") > 0;

    if (result == false)
      PrintFormat("test_sql_insert_values: %s", sql);

    return Test::assert(result, true, "test_sql_insert_values");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_sql_insert_values};

    return Test::run(tests,
                     Test_Config("Simulation Data Manager Test", detail));
  }
};
