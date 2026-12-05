#include <Strings\String.mqh>

class Currency_Format {
public:
  template <typename T>
  static string form(const T number, const int decimal_place = 0,
                     const string seperator = ",") {
    CString result;
    string sign = number < 0 ? "-" : "";

    int decimal_index = -1;

    if (typename(number) == "double" || typename(number) == "float") {
      result.Assign(DoubleToString((double)MathAbs(number), decimal_place));

      decimal_index = result.Find(0, ".");
    } else {
      result.Assign(string(MathAbs(number)));
    }

    int len = (int)result.Len();
    decimal_index = decimal_index > 0 ? decimal_index : len;
    int res = len - (len - decimal_index);

    for (int i = res - 3; i > 0; i -= 3)
      result.Insert(i, seperator);

    return StringFormat("%s%s", sign, result.Str());
  }
};
