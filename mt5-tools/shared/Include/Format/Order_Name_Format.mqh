class Order_Name_Format {
public:
  static string form(const string prefix, const double price) {
    return StringFormat("%s %.3f", prefix, price);
  }
};
