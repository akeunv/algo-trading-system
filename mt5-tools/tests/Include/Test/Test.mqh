#include <Memory\Pointer.mqh>
#include <Test\Type\Test_Config.mqh>
#include <Test\Type\Test_Result.mqh>

class Test {
private:
  static int get_count_by(Test_Result *&results[], bool passed) {
    int count = 0;

    for (int i = 0; i < ArraySize(results); i++) {
      if (results[i].passed == passed)
        count += 1;
    }

    return count;
  }

public:
  static Test_Result *aggregate(Test_Result *&results[], string name) {
    Test_Result *result = new Test_Result(false, name);

    for (int i = 0; i < ArraySize(results); i++) {
      Test_Result r = results[i];
      if (r.passed == false)
        return result;
    }

    result.passed = true;

    return result;
  }

  template <typename T>
  static Test_Result *assert(T actual, T expect, string message = NULL) {
    return new Test_Result(actual == expect, message);
  }

  static Test_Result *assert_near(const double actual, const double expect,
                                  const double tolerance,
                                  const string message = NULL) {
    return new Test_Result(MathAbs(actual - expect) <= tolerance, message);
  }

  static Test_Result *run(Test_Result::Function &tests[], Test_Config &config) {
    Test_Result *results[];

    map(results, tests);

    Test_Result *result = aggregate(results, config.name);

    print(results, config);
    clean(results);

    return result;
  }

  static int map(Test_Result *&results[], Test_Result::Function &tests[]) {
    int count = ArrayResize(results, ArraySize(tests));

    for (int i = 0; i < count; i++) {
      results[i] = Test_Result::process(tests[i]);
    }

    return count;
  }

  static double get_market_price() {
    return SymbolInfoDouble(_Symbol, SYMBOL_BID);
  }

  static void clean(Test_Result *&results[]) {
    Memory::Pointer::remove(results);
  }

  static void print(Test_Result *&results[], Test_Config &config) {
    string header = StringFormat("%s:", config.name);
    int total = ArraySize(results);
    int passed = get_count_by(results, true);

    PrintFormat("%-30s %s (%02d / %02d)", header,
                passed == total ? "Passed" : "Failed", passed, total);

    if (config.detail)
      print_detail(results);

    Print("");
  }

  static void print_detail(Test_Result *&results[]) {
    for (int i = 0; i < ArraySize(results); i++) {
      Test_Result r = results[i];
      string header = StringFormat("Test %02d %s:", i + 1, r.message);

      PrintFormat("%-70s %s", header, r.passed ? "Passed" : "Failed");
    }
  }
};
