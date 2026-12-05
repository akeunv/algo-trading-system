#include <Engine\API_Service_Receiver.mqh>
#include <Engine\API_Service_Sender.mqh>
#include <Engine\API_Service_Updater.mqh>
#include <Engine\Candle_Indicator.mqh>
#include <Engine\Configuration.mqh>
#include <Engine\Enum_Update_Mode.mqh>
#include <Engine\Printer.mqh>
#include <Engine\Transaction_Map.mqh>
#include <Engine\Transaction_Mapper.mqh>
#include <Engine\Validator.mqh>
#include <Grid_Strategy\Grid.mqh>
#include <Model\Model.mqh>
#include <Model\Simulation_Model.mqh>

class Initializer {
public:
  static void initialize(Model &out) {
    out.requirement.prefix = Defaults::GRID_PREFIX;
    out.requirement.cost_max = NULL;
    out.requirement.price_max = NULL;
    out.requirement.price_min = Defaults::GRID_PRICE_MIN;
    out.requirement.exit_distance = Defaults::GRID_EXIT_DISTANCE;
    out.requirement.volume_max = Defaults::GRID_VOLUME_MAX;
    out.requirement.volume_min = Defaults::GRID_VOLUME_MIN;

    out.calculation.symbol = _Symbol;
    out.calculation.expiry = Defaults::ORDER_EXPIRY_HHMM;
    out.calculation.gap_a = Defaults::GRID_GAP_A;
    out.calculation.gap_d = Defaults::GRID_GAP_D;
    out.calculation.volume = Defaults::GRID_VOLUME;
    out.calculation.count = Defaults::GRID_COUNT;

    out.api.at = NULL;
    out.api.receive_candles = API_Service_Receiver::receive;
    out.api.receive_atr = API_Service_Receiver::receive_atr;
    out.api.receive_ema = API_Service_Receiver::receive_ema;
    out.api.receive_market = API_Service_Receiver::receive;
    out.api.receive_orders = API_Service_Receiver::receive;
    out.api.receive_positions = API_Service_Receiver::receive;
    out.api.send = API_Service_Sender::send;
    out.api.update = API_Service_Updater::update;

    out.callback.map = Transaction_Map::map_limit_buy;

    out.indication.trend_candle = UNDEFINED;
    out.indication.trend_ma = UNDEFINED;

    out.operation.update_mode = UPDATE_UE;

    Task_Result_Model r = {};

    out.task_result = r;

    out.task.map = Transaction_Mapper::map;
    out.task.print = Printer::print;
    out.task.send = API_Service_Sender::send;
    out.task.validate = Validator::validate;

    Grid::configure(out);
  }

  static void initialize(Model &out1, Simulation_Model &out2) {
    initialize(out1);

    out1.task.print = NULL;

    out1.calculation.count = 20;
    out1.calculation.gap_a = 10.0;
    out1.requirement.exit_distance = 25.0;

    out2.balance = 0.0;
    out2.exit_distance = out1.requirement.exit_distance;
    out2.timeframe = PERIOD_M1;
    out2.symbol = out1.calculation.symbol;
    out2.update_mode = out1.operation.update_mode;
    out2.interval_ms = 1;
  }
};
