enum ENUM_DIRECTION { DIRECTION_BOTH, DIRECTION_BEAR, DIRECTION_BULL };

enum ENUM_SIGNAL_RSI { RSI_MD, RSI_OB, RSI_OS };

enum ENUM_TYPE_SIGNAL { SG_NA, SG_BUY, SG_SELL };

struct Cache_GP {
  int count_position;
};

struct Input_Burst {
  double burst_percent;
};

struct Input_Grid {
  ENUM_TIMEFRAMES timeframe;
  datetime expiry;
  string prefix;
  string symbol;
  double gap_e;
  double gap_o;
  double volume;
  int count;
};

struct Input_GP {
  string prefix;
  string symbol;
  double gap_e;
  double gap_o;
  double price_max;
  double price_min;
  double volume;
};

struct Input_Grid_Dynamic {
  ENUM_TIMEFRAMES timeframe;
  datetime expiry;
  string prefix;
  string symbol;
  double gap_o;
  double gap_e;
  double price_max;
  double price_min;
  double volume;
  int count;
};

struct Input_ISB {
  ENUM_TIMEFRAMES timeframe;
  string prefix;
  string symbol;
  double percent_r;
  double volume;
};

struct Input_MACL {
  ENUM_TIMEFRAMES timeframe;
  string name;
  string symbol;
  double volume;
  int ma_fast_length;
  int ma_slow_length;
};

struct Input_RSI_Count {
  ENUM_TIMEFRAMES timeframe;
  string name;
  string symbol;
  double overbuy;
  double oversell;
  double profit_gap;
  double risk;
  double volume;
  int count;
};

struct Input_RSI_Extreme {
  ENUM_TIMEFRAMES timeframe;
  string name;
  string symbol;
  double atr_mult;
  double overbuy;
  double oversell;
  double profit_buy;
  double profit_sell;
  double risk_buy;
  double risk_sell;
  double volume;
};

struct Input_Supertrend {
  ENUM_TIMEFRAMES timeframe;
  string name;
  string symbol;
  double atr_mult;
  double volume;
  int atr_period;
};

struct Input_STP {
  ENUM_TIMEFRAMES timeframe;
  string name;
  string symbol;
  double atr_mult;
  double percent;
  double volume;
  int atr_period;
};

struct Input_Trade_Panel {
  ENUM_TIMEFRAMES timeframe;
  string prefix;
  string symbol;
  double cost;
  double percent_a;
  double percent_o;
  double percent_s;
  double price_exit;
  double price_max;
  double price_min;
  double price_open;
  double price_stop;
  double profit_p;
  double radius_p;
  double risk_p;
  double volume;
  int count;
};

struct Input_Trend_Follower {
  ENUM_TIMEFRAMES ctf;
  ENUM_TIMEFRAMES htf;
  ENUM_TIMEFRAMES timeframe;
  string name;
  string symbol;
  double atr_multiplier;
  double volume;
  int atr_period;
  int count;
};

struct Input_Trend_Rider {
  ENUM_TIMEFRAMES timeframe;
  string name;
  string symbol;
  double volume;
  double local_low;
  int atr_period;
  int count;
};

struct Input_VWAP_Ride {
  ENUM_TIMEFRAMES timeframe;
  string name;
  string symbol;
  double risk;
  double volume;
  int atr_period;
  int count;
};

struct Input_VWAP {
  ENUM_TIMEFRAMES timeframe;
  string name;
  string symbol;
  double candle_size;
  double distance;
  double profit;
  double risk;
  double volume;
  int count;
};

struct Input_Wave {
  ENUM_TIMEFRAMES timeframe;
  datetime expiry;
  string name;
  string symbol;
  double atr_mlt;
  double volume;
  int count;
};

struct Order {
  ENUM_ORDER_TYPE type;
  string name;
  string symbol;
  datetime expiry;
  double price_exit;
  double price_open;
  double price_stop;
  double reward;
  double volume;
  int count;
  ulong ticket;
};

struct Position {
  ENUM_POSITION_TYPE type;
  string name;
  string symbol;
  double price_exit;
  double price_open;
  double price_stop;
  double volume;
  ulong ticket;
};

struct Supertrend {
  ENUM_TIMEFRAMES timeframe;
  datetime timestamp;
  string symbol;
  double lower;
  double upper;
};

struct STP {
  ENUM_DIRECTION direction;
  ENUM_TIMEFRAMES timeframe;
  datetime timestamp;
  string symbol;
  double trail_stop;
};

struct VWAP {
  ENUM_TIMEFRAMES timeframe;
  datetime timestamp;
  string symbol;
  double vwap;
};
