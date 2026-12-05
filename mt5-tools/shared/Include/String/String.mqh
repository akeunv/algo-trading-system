class String {
public:
  static string to_string(const bool is_true) {
    return is_true ? "True" : "False";
  }

  static bool is_null_or_empty(const string str) {
    return str == NULL || str == "";
  }

  static bool does_begin_with(const string str, const string to_find) {
    return StringFind(str, to_find) == 0;
  }

  static bool does_contain(const string str, const string to_find) {
    return StringFind(str, to_find) >= 0;
  }
};
