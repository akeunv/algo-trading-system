struct MA_Model {
  struct In {
    ENUM_TIMEFRAMES timeframe;
    string symbol;
    datetime at;
    int period;
    int shift;
  } i;

  struct Out {
    double sma;
    double ema;
  } o;
};
