#include <Collection\Array.mqh>
#include <Engine\Calculator.mqh>
#include <Engine\Configuration.mqh>
#include <Engine\History.mqh>
#include <Engine\Position_Updater.mqh>
#include <Format\Order_Name_Format.mqh>
#include <Model\Model.mqh>
#include <Model\Validation_Model.mqh>

class Camarilla {
private:
  static string trim(const string prefix, const ENUM_TIMEFRAMES timeframe) {
    switch (timeframe) {
    case PERIOD_W1:
      return StringFormat("%sW", prefix);
    case PERIOD_D1:
      return StringFormat("%sD", prefix);
    }

    return prefix;
  }

  static double trim_a(double price) {
    double m = MathMod(price, 5.0);

    return price - m + 5.0;
  }

  static double trim_d(double price) {
    double m = MathMod(price, 5.0);

    return price - m;
  }

protected:
  static Order_Model init(const Calculation_Model &calculation,
                          const string prefix, const ENUM_TIMEFRAMES timeframe,
                          const double price_exit, const double price_open) {
    Order_Model out = {};

    map(out, calculation, prefix, timeframe, price_exit, price_open);

    return out;
  }

  static void map(Order_Model &out, const Calculation_Model &calculation,
                  const string prefix, const ENUM_TIMEFRAMES timeframe,
                  const double price_exit, const double price_open) {
    string p = trim(prefix, timeframe);

    out.expiry = calculation.expiry;
    out.symbol = calculation.symbol;
    out.name = Order_Name_Format::form(p, price_open);
    out.volume = calculation.volume;
    out.price_exit = NormalizeDouble(0, 3);
    out.price_open = NormalizeDouble(price_open, 3);
  }

  static bool produce(Order_Model &outs[], const Model &in,
                      const ENUM_TIMEFRAMES timeframe) {
    Candle_Model cs[];

    if (false == History::read(cs, in.api, Symbol(), timeframe, 1, 1))
      return false;

    double c = cs[0].o.c;
    double h = cs[0].o.h;
    double l = cs[0].o.l;
    double r = h - l;

    double c1 = 1.1 / 12;
    double c2 = 1.1 / 6;
    double c3 = 1.1 / 4;
    double c4 = 1.1 / 2;

    double r1 = c + r * c1;
    double r2 = c + r * c2;
    double r3 = c + r * c3;
    double r4 = c + r * c4;

    double s1 = c - r * c1;
    double s2 = c - r * c2;
    double s3 = c - r * c3;
    double s4 = c - r * c4;

    Array::add(outs, init(in.calculation, in.requirement.prefix, timeframe,
                          trim_d(r3), trim_a(s3)));
    Array::add(outs, init(in.calculation, in.requirement.prefix, timeframe,
                          trim_d(r4), trim_a(s4)));

    return true;
  }

public:
  static void configure(Model &io) {
    io.requirement.prefix = Defaults::CAMARILLA_PREFIX;

    io.callback.is_valid = Camarilla::is_valid;
    io.task.indicate = NULL;
    io.task.calculate = Camarilla::calculate;
    io.task.produce = Camarilla::produce;
    io.task.update = Position_Updater::update;
  }

  static ENUM_RESULT calculate(Model &io) {
    io.calculation.expiry = Calculator::calculate_expiry(io.calculation.expiry);

    return SUCCESS;
  }

  // Produces the orders of both timeframes, or none when one of them fails.
  static ENUM_RESULT produce(Order_Model &outs[], const Model &in) {
    bool w = produce(outs, in, PERIOD_W1);
    bool d = produce(outs, in, PERIOD_D1);

    if (w && d)
      return SUCCESS;

    ArrayResize(outs, 0);

    return FAIL;
  }

  static bool is_valid(const Validation_Model &in) {
    return in.name == SUCCESS && in.order_existence == SUCCESS &&
           in.position_existence == SUCCESS &&
           in.price_open_with_market == SUCCESS &&
           in.volume_with_max == SUCCESS && in.volume_with_min == SUCCESS;
  }
};
