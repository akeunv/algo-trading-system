#include <Engine\Calculator.mqh>
#include <Test\Test.mqh>

class Calculator_Test : Calculator {
public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_calculate_expiry_next_day,
                                     test_calculate_expiry_friday_to_monday};

    return Test::run(tests, Test_Config("Calculator Test", detail));
  }

  static Test_Result *test_calculate_expiry_next_day() {
    // clang-format off
    datetime result = Calculator::calculate_expiry(D'1970.01.01 01:05',
                                                // clang-format on
                                                // clang-format off
                                                   D'2026.11.18 15:30');
    // clang-format on

    // clang-format off
    return Test::assert(result, D'2026.11.19 01:05',
                       // clang-format on
                       "test_calculate_expiry_next_day");
  }

  static Test_Result *test_calculate_expiry_friday_to_monday() {
    // clang-format off
    datetime result = Calculator::calculate_expiry(D'1970.01.01 01:05',
                                                // clang-format on
                                                // clang-format off
                                                   D'2026.11.20 15:30');
    // clang-format on

    // clang-format off
    return Test::assert(result, D'2026.11.23 01:05',
                       // clang-format on
                       "test_calculate_expiry_friday_to_monday");
  }
};
