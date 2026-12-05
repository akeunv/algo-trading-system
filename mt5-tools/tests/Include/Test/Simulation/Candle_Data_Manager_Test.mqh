#include <Simulation\Candle_Data_Manager.mqh>
#include <Test\Test.mqh>

class Candle_Data_Manager_Test {
private:
  static int open() {
    return DatabaseOpen("candle_test.sqlite", DATABASE_OPEN_MEMORY |
                                                  DATABASE_OPEN_READWRITE |
                                                  DATABASE_OPEN_CREATE);
  }

  static Candle_Model candle(const datetime time) {
    Candle_Model out = {};

    out.o.t = time;
    out.o.o = 4500.0;
    out.o.h = 4510.0;
    out.o.l = 4490.0;
    out.o.c = 4505.0;

    return out;
  }

  static int count(const int handle) {
    Candle_Model cs[];

    if (false == Candle_Data_Manager::read(cs, "2026.02", "T", handle))
      return -1;

    return ArraySize(cs);
  }

protected:
  static Test_Result *test_write_same_candle_twice() {
    int handle = open();
    // clang-format off
    datetime time = D'2026.02.02 10:00';
    // clang-format on

    bool ok = handle != INVALID_HANDLE &&
              Candle_Data_Manager::create("T", handle) &&
              Candle_Data_Manager::write(candle(time), "T", handle) &&
              Candle_Data_Manager::write(candle(time), "T", handle);
    int c = count(handle);

    Candle_Data_Manager::close(handle);

    return Test::assert(ok && c == 1, true, "test_write_same_candle_twice");
  }

  static Test_Result *test_write_two_candles() {
    int handle = open();
    // clang-format off
    datetime time = D'2026.02.02 10:00';
    // clang-format on

    bool ok = handle != INVALID_HANDLE &&
              Candle_Data_Manager::create("T", handle) &&
              Candle_Data_Manager::write(candle(time), "T", handle) &&
              Candle_Data_Manager::write(candle(time + 60), "T", handle);
    int c = count(handle);

    Candle_Data_Manager::close(handle);

    return Test::assert(ok && c == 2, true, "test_write_two_candles");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {test_write_same_candle_twice,
                                     test_write_two_candles};

    return Test::run(tests, Test_Config("Candle Data Manager Test", detail));
  }
};
