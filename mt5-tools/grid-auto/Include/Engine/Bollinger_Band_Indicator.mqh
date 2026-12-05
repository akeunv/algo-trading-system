#include <Model\Bollinger_Band_Model.mqh>

class Bollinger_Band_Indicator {
public:
  static bool indicate(Bollinger_Band_Model &io) {
    string symbol = io.i.symbol == "" ? _Symbol : io.i.symbol;
    int handle = iBands(symbol, io.i.timeframe, io.i.period, 0, io.i.deviation,
                        PRICE_CLOSE);

    if (handle == INVALID_HANDLE) {
      Print("Failed to create Bollinger Bands: ", GetLastError());
      return false;
    }

    for (int attempt = 0; attempt < 20 && BarsCalculated(handle) <= 0;
         attempt++)
      Sleep(100);

    double bot[], mid[], top[];

    bool copied = CopyBuffer(handle, 0, io.i.shift, 1, mid) > 0 &&
                  CopyBuffer(handle, 1, io.i.shift, 1, top) > 0 &&
                  CopyBuffer(handle, 2, io.i.shift, 1, bot) > 0;

    IndicatorRelease(handle);

    if (false == copied) {
      Print("Failed to copy Bollinger Band values: ", GetLastError());
      return false;
    }

    io.o.bot = bot[0];
    io.o.mid = mid[0];
    io.o.top = top[0];

    return true;
  }
};
