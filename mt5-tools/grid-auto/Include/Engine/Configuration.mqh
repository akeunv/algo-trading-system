#include <Accumulation\Accumulation_Type.mqh>

#define GRID_COUNT_DEFAULT 1
#define GRID_GAP_A_DEFAULT 50.0
#define GRID_GAP_D_DEFAULT 100.0
#define GRID_PRICE_MIN_DEFAULT 3400.0
#define GRID_EXIT_DISTANCE_DEFAULT 1000.0

namespace Defaults {
static const ACCUMULATION_TYPE ACCUMULATION_SIZING = FIXED;
static const string ACCUMULATION_PREFIX = "A";
static const double ACCUMULATION_BUDGET = 300.0;
static const double ACCUMULATION_GAP = 1.0;
static const double ACCUMULATION_VOLUME = 0.01;
static const double ACCUMULATION_VOLUME_MAX = 0.5;

static const string CAMARILLA_PREFIX = "C";

static const string GRID_PREFIX = "G";
static const int GRID_COUNT = GRID_COUNT_DEFAULT;
static const double GRID_GAP_A = GRID_GAP_A_DEFAULT;
static const double GRID_GAP_D = GRID_GAP_D_DEFAULT;
static const double GRID_PRICE_MIN = GRID_PRICE_MIN_DEFAULT;
static const double GRID_EXIT_DISTANCE = GRID_EXIT_DISTANCE_DEFAULT;
static const double GRID_VOLUME_MAX = 0.2;
static const double GRID_VOLUME_MIN = 0.01;
static const double GRID_VOLUME = 0.01;

// clang-format off
static const datetime ORDER_EXPIRY_HHMM = D'1970.01.01 01:05';
// clang-format on

static const string RIDE_PREFIX = "R";
static const ENUM_TIMEFRAMES RIDE_TIMEFRAME = PERIOD_D1;
static const double RIDE_DISTRIBUTION_LOW = 4900.0;
static const double RIDE_GAP_A = 1.0;
static const double RIDE_GAP_D = 10.0;
static const double RIDE_VOLUME = 0.01;
static const double RIDE_VOLUME_MAX = 0.5;
} // namespace Defaults
