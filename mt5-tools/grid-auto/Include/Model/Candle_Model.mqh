struct Candle_Model {
  struct In {
    ENUM_TIMEFRAMES timeframe;
    string symbol;
    datetime at;
    int shift;
  } i;

  struct Out {
    datetime t;
    double c;
    double h;
    double l;
    double o;
    int i;
  } o;
};
