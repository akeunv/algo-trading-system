#include <Model\Model.mqh>
#include <Model\Simulation_Model.mqh>
#include <Simulation\Column.mqh>
#include <Simulation\Data_Manager.mqh>

class Simulation_Data_Manager : Data_Manager {
protected:
  static string sql_create_table(const string tb_name) {
    return StringFormat(
        "CREATE TABLE %s ("
        "%s  INTEGER PRIMARY KEY AUTOINCREMENT, "
        "%s  TEXT,       "
        "%s  TEXT,       "
        "%s  FLOAT,      "
        "%s  FLOAT,      "
        "%s  FLOAT,      "
        "%s  FLOAT,      "
        "%s  FLOAT,      "
        "%s  FLOAT,      "
        "%s  INTEGER,    "
        "%s  INTEGER     "
        ");",

        tb_name,

        COLUMN_SIMULATION_INTEGER_ID, COLUMN_SIMULATION_TEXT_BEGIN,
        COLUMN_SIMULATION_TEXT_END, COLUMN_SIMULATION_FLOAT_GAP_A,
        COLUMN_SIMULATION_FLOAT_GAP_D, COLUMN_SIMULATION_FLOAT_EXIT_DISTANCE,
        COLUMN_SIMULATION_FLOAT_BALANCE, COLUMN_SIMULATION_FLOAT_UNREALIZED,
        COLUMN_SIMULATION_FLOAT_UNREALIZED_LOW, COLUMN_SIMULATION_INTEGER_POS_T,
        COLUMN_SIMULATION_INTEGER_POS_W);
  }

  static string sql_insert(const Model &in1, const Simulation_Model &in2,
                           const string tb_name) {
    return StringFormat(
        "INSERT INTO %s   (%s,     %s,   %s,   %s,   %s,   %s,   %s,   %s,   "
        "%s, %s) "
        "Values           ('%s',   '%s', %.1f, %.1f, %.1f, %.3f, %.3f, %.3f, "
        "%d, %d);",

        tb_name,

        COLUMN_SIMULATION_TEXT_BEGIN, COLUMN_SIMULATION_TEXT_END,
        COLUMN_SIMULATION_FLOAT_GAP_A, COLUMN_SIMULATION_FLOAT_GAP_D,
        COLUMN_SIMULATION_FLOAT_EXIT_DISTANCE, COLUMN_SIMULATION_FLOAT_BALANCE,
        COLUMN_SIMULATION_FLOAT_UNREALIZED,
        COLUMN_SIMULATION_FLOAT_UNREALIZED_LOW, COLUMN_SIMULATION_INTEGER_POS_T,
        COLUMN_SIMULATION_INTEGER_POS_W,

        (string)in2.begin, (string)in2.end, in1.calculation.gap_a,
        in1.calculation.gap_d, in1.requirement.exit_distance, in2.balance,
        in2.unrealized, in2.unrealized_low, in2.position_count_total,
        in2.position_count_winning);
  }

public:
  using Data_Manager::close;

  static int open(const string db_name) {
    return Data_Manager::open(db_name,
                              DATABASE_OPEN_CREATE | DATABASE_OPEN_READWRITE);
  }

  static bool create(const string tb_name, const int handle) {
    return Data_Manager::create(tb_name, sql_create_table(tb_name), handle);
  }

  static bool write(const Model &in1, const Simulation_Model &in2,
                    const string tb_name, const int handle) {
    return Data_Manager::write(sql_insert(in1, in2, tb_name), handle);
  }
};
