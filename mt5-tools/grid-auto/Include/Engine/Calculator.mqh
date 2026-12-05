#include <Model\Calculation_Model.mqh>

class Calculator {
public:
  // clang-format off
  static datetime calculate_expiry(const datetime hhmm = D'1970.01.01 01:05') {
    // clang-format on
    return calculate_expiry(hhmm, TimeCurrent());
  }

  static datetime calculate_expiry(const datetime hhmm, const datetime now) {
    MqlDateTime now_parts = {};

    TimeToStruct(now, now_parts);

    int days = now_parts.day_of_week == FRIDAY ? 3 : 1;
    datetime day_added = now + PeriodSeconds(PERIOD_D1) * days;
    string time = TimeToString(hhmm, TIME_MINUTES);
    string date = TimeToString(day_added, TIME_DATE);

    return StringToTime(StringFormat("%s %s", date, time));
  }

  static void calculate(Calculation_Model &io) {
    io.expiry = calculate_expiry(io.expiry);
  }
};
