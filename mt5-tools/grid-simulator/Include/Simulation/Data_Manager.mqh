class Data_Manager {
protected:
  static int get_column_count(const int request) {
    return DatabaseColumnsCount(request);
  }

  static bool execute(const string sql, const int handle) {
    if (false == DatabaseExecute(handle, sql)) {
      Print("Failed to execute", GetLastError());
      return false;
    }

    return true;
  }

  static bool to_datetime(datetime &out, const int column, const int request) {
    string o = "";

    if (false == DatabaseColumnText(request, column, o))
      return false;

    out = StringToTime(o);

    return true;
  }

  static bool to_double(double &out, const int column, const int request) {
    return DatabaseColumnDouble(request, column, out);
  }

  static bool to_int(int &out, const int column, const int request) {
    return DatabaseColumnInteger(request, column, out);
  }

  static bool read_column_name(string &out, const int column,
                               const int request) {
    return DatabaseColumnName(request, column, out);
  }

public:
  static int open(const string db_name,
                  const int flags = DATABASE_OPEN_READWRITE) {
    return DatabaseOpen(StringFormat("%s.sqlite", db_name), flags);
  }

  static int prepare(const string sql, const int handle) {
    return DatabasePrepare(handle, sql);
  }

  static bool close(const int handle, const bool success = true) {
    DatabaseClose(handle);

    return success;
  }

  static bool create(const string tb_name, const string schema,
                     const int handle) {
    return DatabaseTableExists(handle, tb_name) || execute(schema, handle);
  }

  static bool finalize(const int request, const bool success = true) {
    DatabaseFinalize(request);

    return success;
  }

  static bool read(const int request) { return DatabaseRead(request); }

  static bool write(const string sql, const int handle) {
    return execute(sql, handle);
  }
};
