struct Bollinger_Band_Model {
  struct In {
    ENUM_TIMEFRAMES timeframe;
    string symbol;
    int period;
    int shift;
    double deviation;
  } i;

  struct Out {
    double bot;
    double mid;
    double top;
  } o;
};
