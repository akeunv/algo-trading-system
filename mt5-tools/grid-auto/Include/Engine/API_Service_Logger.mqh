#include <Model\API_Service_Result_Model.mqh>

class API_Service_Logger {
public:
  static void write_error(API_Service_Result_Model &out,
                          const MqlTradeRequest &in) {
    out.message = StringFormat(
        "Request Error (%d) %s | Exit: %.1f | Volume: %.2f | Symbol: %s | "
        "Price: %.1f | Expiry: %s | Action: %s | Type: %s",
        GetLastError(), in.comment, in.tp, in.volume, in.symbol, in.price,
        TimeToString(in.expiration, TIME_DATE | TIME_MINUTES | TIME_SECONDS),
        EnumToString(in.action), EnumToString(in.type));
  }

  static void write_success(API_Service_Result_Model &out,
                            const MqlTradeRequest &in) {
    out.message = StringFormat("%-20s | %-20s | %-20s",
                               StringFormat("Placed:   %7s", in.comment),
                               StringFormat("Exit:     %7.2f", in.tp),
                               StringFormat("Volume:   %7.2f", in.volume));
  }
};
