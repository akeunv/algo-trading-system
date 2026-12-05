struct ATR_Model {
  struct In {
    ENUM_TIMEFRAMES timeframe;
    string symbol;
    datetime at;
    int period;
  } i;

  struct Out {
    double acr;
    double atr;
  } o;
};
