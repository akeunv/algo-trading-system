#include <Collection\Array.mqh>
#include <Format\Currency_Format.mqh>
#include <Model\Candle_Model.mqh>
#include <Simulation\Column.mqh>
#include <Simulation\Data_Manager.mqh>

class Candle_Data_Manager : Data_Manager {
protected:
  static string sql_create_table(const string tb_name) {
    return StringFormat("CREATE TABLE %s ("
                        "%s  INTEGER PRIMARY KEY AUTOINCREMENT, "
                        "%s  TEXT,     "
                        "%s  FLOAT,    "
                        "%s  FLOAT,    "
                        "%s  FLOAT,    "
                        "%s  FLOAT     "
                        ");",

                        tb_name,

                        COLUMN_CANDLE_INTEGER_ID, COLUMN_CANDLE_TEXT_TIME,
                        COLUMN_CANDLE_FLOAT_CLOSE, COLUMN_CANDLE_FLOAT_OPEN,
                        COLUMN_CANDLE_FLOAT_HIGH, COLUMN_CANDLE_FLOAT_LOW);
  }

  static string sql_select(const string date, const string tb_name) {
    return StringFormat("SELECT * FROM %s "
                        "WHERE %s LIKE '%s%%'"
                        "ORDER BY %s ASC",

                        tb_name, COLUMN_CANDLE_TEXT_TIME, date,
                        COLUMN_CANDLE_TEXT_TIME);
  }

  static string sql_create_index(const string tb_name) {
    return StringFormat("CREATE INDEX IF NOT EXISTS %s_%s ON %s (%s);",

                        tb_name, COLUMN_CANDLE_TEXT_TIME, tb_name,
                        COLUMN_CANDLE_TEXT_TIME);
  }

  static string sql_insert(const Candle_Model &in, const string tb_name) {
    return StringFormat("INSERT INTO %s   (%s,     %s,   %s,   %s,   %s    ) "
                        "SELECT           '%s',    %.3f, %.3f, %.3f, %.3f    "
                        "WHERE NOT EXISTS (SELECT 1 FROM %s WHERE %s = '%s');",

                        tb_name,

                        COLUMN_CANDLE_TEXT_TIME, COLUMN_CANDLE_FLOAT_CLOSE,
                        COLUMN_CANDLE_FLOAT_OPEN, COLUMN_CANDLE_FLOAT_HIGH,
                        COLUMN_CANDLE_FLOAT_LOW,

                        (string)in.o.t, in.o.c, in.o.o, in.o.h, in.o.l,

                        tb_name, COLUMN_CANDLE_TEXT_TIME, (string)in.o.t);
  }

  static bool map(Candle_Model &out, const string column_name, const int column,
                  const int request) {
    if (column_name == COLUMN_CANDLE_TEXT_TIME)
      return Data_Manager::to_datetime(out.o.t, column, request);

    if (column_name == COLUMN_CANDLE_FLOAT_CLOSE)
      return Data_Manager::to_double(out.o.c, column, request);

    if (column_name == COLUMN_CANDLE_FLOAT_HIGH)
      return Data_Manager::to_double(out.o.h, column, request);

    if (column_name == COLUMN_CANDLE_FLOAT_LOW)
      return Data_Manager::to_double(out.o.l, column, request);

    if (column_name == COLUMN_CANDLE_FLOAT_OPEN)
      return Data_Manager::to_double(out.o.o, column, request);

    if (column_name == COLUMN_CANDLE_INTEGER_ID)
      return Data_Manager::to_int(out.o.i, column, request);

    return false;
  }

public:
  using Data_Manager::close;
  using Data_Manager::open;

  static bool create(const string tb_name, const int handle) {
    return Data_Manager::create(tb_name, sql_create_table(tb_name), handle) &&
           Data_Manager::execute(sql_create_index(tb_name), handle);
  }

  static bool read(Candle_Model &outs[], const string date,
                   const string tb_name, const int handle) {
    int r = Data_Manager::prepare(sql_select(date, tb_name), handle);
    int c = Data_Manager::get_column_count(r);

    while (Data_Manager::read(r)) {
      Candle_Model m = {};

      for (int i = 0; i < c; i++) {
        string n = "";

        if (false == Data_Manager::read_column_name(n, i, r) ||
            false == map(m, n, i, r)) {
          return Data_Manager::finalize(r, false);
        }
      }

      Array::add(outs, m);
    }

    return Data_Manager::finalize(r);
  }

  static bool write(const Candle_Model &in, const string tb_name,
                    const int handle) {
    return Data_Manager::write(sql_insert(in, tb_name), handle);
  }

  static void filter(Candle_Model &ios[], const datetime &begin) {
    Candle_Model cs[];
    const long b = (long)begin;

    for (int i = 0; i < ArraySize(ios); i++) {
      const Candle_Model c = ios[i];
      const long t = (long)c.o.t;

      if (t < b)
        continue;

      Array::add(cs, c);
    }

    Array::copy(ios, cs);
  }

  static void print(const Candle_Model &in, const int index) {
    PrintFormat("%-10s | %-10s | %-30s | %-20s | %-20s | %-20s | %-20s",
                StringFormat("%05d", index), StringFormat("%05d", in.o.i),
                StringFormat("T:  %20s", (string)in.o.t),
                StringFormat("C:  %9s", Currency_Format::form(in.o.c, 3)),
                StringFormat("O:  %9s", Currency_Format::form(in.o.o, 3)),
                StringFormat("H:  %9s", Currency_Format::form(in.o.h, 3)),
                StringFormat("L:  %9s", Currency_Format::form(in.o.l, 3)));
  }
};
