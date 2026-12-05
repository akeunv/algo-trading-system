#include <Accumulation\Accumulation_Calculator.mqh>
#include <Accumulation\Accumulation_Factory.mqh>
#include <Model\Model.mqh>
#include <Model\Order_Model.mqh>
#include <String\String.mqh>
#include <Test\Test.mqh>

class Accumulation_Factory_Test {
private:
  static Calculation_Model init_cm(ACCUMULATION_TYPE t) {
    Calculation_Model out = {};
    out.accumulation_type = t;
    out.budget = 500.0;
    out.gap_a = 5.0;
    out.volume = 0.1;

    Accumulation_Calculator::calculate(out);

    return out;
  }

  static Model init(ACCUMULATION_TYPE t) {
    Model out = Model();

    out.calculation = init_cm(t);
    out.requirement.prefix = "T";

    return out;
  }

protected:
  static Test_Result *test_cddg_accumulation_high_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDG);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[0];

    return Test::assert(o.price_open, m.calculation.accumulation_high,
                        "test_cddg_accumulation_high_true");
  }

  static Test_Result *test_cddg_accumulation_low_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDG);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[m.calculation.count - 1];

    return Test::assert(o.price_open, m.calculation.accumulation_low,
                        "test_cddg_accumulation_low_true");
  }

  static Test_Result *test_cddg_count_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDG);

    Accumulation_Factory::produce(os, m);

    return Test::assert(ArraySize(os), m.calculation.count,
                        "test_cddg_count_true");
  }

  static Test_Result *test_cddg_expiry_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDG);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[m.calculation.count - 1];

    return Test::assert(o.expiry, m.calculation.expiry,
                        "test_cddg_expiry_true");
  }

  static Test_Result *test_cddg_gap_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDG);

    Accumulation_Factory::produce(os, m);

    Order_Model o1 = os[0];
    Order_Model o2 = os[1];
    double g = NormalizeDouble(o1.price_open - o2.price_open, 2);
    bool r = g <= m.calculation.gap_a;

    return Test::assert(r, true, "test_cddg_gap_true");
  }

  static Test_Result *test_cddg_prefix_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDG);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[m.calculation.count - 1];
    bool r = String::does_contain(o.name, m.requirement.prefix);

    return Test::assert(r, true, "test_cddg_prefix_true");
  }

  static Test_Result *test_cddg_price_volume_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDG);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[m.calculation.count - 1];

    return Test::assert(o.volume, m.calculation.volume,
                        "test_cddg_price_volume_true");
  }

  static Test_Result *test_cddr_accumulation_high_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDR);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[0];

    return Test::assert(o.price_open, m.calculation.accumulation_high,
                        "test_cddr_accumulation_high_true");
  }

  static Test_Result *test_cddr_accumulation_low_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDR);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[m.calculation.count - 1];

    return Test::assert(o.price_open, m.calculation.accumulation_low,
                        "test_cddr_accumulation_low_true");
  }

  static Test_Result *test_cddr_count_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDR);

    Accumulation_Factory::produce(os, m);

    return Test::assert(ArraySize(os), m.calculation.count,
                        "test_cddr_count_true");
  }

  static Test_Result *test_cddr_expiry_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDR);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[m.calculation.count - 1];

    return Test::assert(o.expiry, m.calculation.expiry,
                        "test_cddr_expiry_true");
  }

  static Test_Result *test_cddr_gap_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDR);

    Accumulation_Factory::produce(os, m);

    Order_Model o1 = os[0];
    Order_Model o2 = os[1];
    double g = o1.price_open - o2.price_open;
    bool r = g <= m.calculation.gap_a;

    return Test::assert(r, true, "test_cddr_gap_true");
  }

  static Test_Result *test_cddr_prefix_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDR);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[m.calculation.count - 1];
    bool r = String::does_contain(o.name, m.requirement.prefix);

    return Test::assert(r, true, "test_cddr_prefix_true");
  }

  static Test_Result *test_cddr_price_volume_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::CDDR);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[m.calculation.count - 1];

    return Test::assert(o.volume, m.calculation.volume,
                        "test_cddr_price_volume_true");
  }

  static Test_Result *test_fixed_accumulation_high_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::FIXED);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[0];

    return Test::assert(o.price_open, m.calculation.accumulation_high,
                        "test_fixed_accumulation_high_true");
  }

  static Test_Result *test_fixed_accumulation_low_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::FIXED);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[m.calculation.count - 1];

    return Test::assert(o.price_open, m.calculation.accumulation_low,
                        "test_fixed_accumulation_low_true");
  }

  static Test_Result *test_fixed_count_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::FIXED);

    Accumulation_Factory::produce(os, m);

    return Test::assert(ArraySize(os), m.calculation.count,
                        "test_fixed_count_true");
  }

  static Test_Result *test_fixed_expiry_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::FIXED);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[m.calculation.count - 1];

    return Test::assert(o.expiry, m.calculation.expiry,
                        "test_fixed_expiry_true");
  }

  static Test_Result *test_fixed_gap_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::FIXED);

    Accumulation_Factory::produce(os, m);

    Order_Model o1 = os[0];
    Order_Model o2 = os[1];
    double g = o1.price_open - o2.price_open;
    bool r = g <= m.calculation.gap_a;

    return Test::assert(r, true, "test_fixed_gap_true");
  }

  static Test_Result *test_fixed_prefix_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::FIXED);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[m.calculation.count - 1];
    bool r = String::does_contain(o.name, m.requirement.prefix);

    return Test::assert(r, true, "test_fixed_prefix_true");
  }

  static Test_Result *test_fixed_volume_true() {
    Order_Model os[];
    Model m = init(ACCUMULATION_TYPE::FIXED);

    Accumulation_Factory::produce(os, m);

    Order_Model o = os[m.calculation.count - 1];

    return Test::assert(o.volume, m.calculation.volume,
                        "test_fixed_volume_true");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {
        test_cddg_accumulation_high_true,
        test_cddg_accumulation_low_true,
        test_cddg_count_true,
        test_cddg_expiry_true,
        test_cddg_gap_true,
        test_cddg_prefix_true,
        test_cddg_price_volume_true,

        test_cddr_accumulation_high_true,
        test_cddr_accumulation_low_true,
        test_cddr_count_true,
        test_cddr_expiry_true,
        test_cddr_gap_true,
        test_cddr_prefix_true,
        test_cddr_price_volume_true,

        test_fixed_accumulation_high_true,
        test_fixed_accumulation_low_true,
        test_fixed_count_true,
        test_fixed_expiry_true,
        test_fixed_gap_true,
        test_fixed_prefix_true,
        test_fixed_volume_true,
    };

    return Test::run(tests, Test_Config("Accumulation Factory Test", detail));
  }
};
