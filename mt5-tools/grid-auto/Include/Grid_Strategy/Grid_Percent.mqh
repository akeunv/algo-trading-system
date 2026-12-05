#include <Collection\Array.mqh>
#include <Engine\Calculator.mqh>
#include <Engine\Position_Updater.mqh>
#include <Format\Order_Name_Format.mqh>
#include <Grid_Strategy\Grid.mqh>
#include <Model\Model.mqh>
#include <Model\Validation_Model.mqh>

class Grid_Percent : Grid {
private:
  class Grid_Position_Updater : Position_Updater {
  public:
    using Position_Updater::receive_prefixed_positions;
    using Position_Updater::sort_by_price_open_desc;

    static void update(Position_Model &ios[],
                       const Calculation_Model &calculation) {
      switch (calculation.order_type) {
      case BUY:
        update_for_buy(ios);
        break;
      case SELL:
        update_for_sell(ios);
        break;
      }
    }

    static void update_for_buy(Position_Model &ios[]) {
      Position_Model ps[];
      Position_Model ts[];

      Array::copy(ts, ios);
      sort_by_price_exit_desc(ts);

      for (int i = 0; i < ArraySize(ios); i++) {
        Position_Model m = ios[i];

        for (int j = ArraySize(ts) - 1; j >= 0; j--) {
          Position_Model t = ts[j];

          if (t.price_exit - m.price_open > 0) {
            m.price_exit = t.price_exit;
            Array::remove(ts, j);
          }
        }

        Array::add(ps, m);
      }

      Array::copy(ios, ps);
    }

    static void update_for_sell(Position_Model &ios[]) {
      Position_Model ps[];
      Position_Model ts[];

      Array::copy(ts, ios);
      sort_by_price_exit_desc(ts);

      for (int i = ArraySize(ios) - 1; i >= 0; i--) {
        Position_Model m = ios[i];

        for (int j = 0; j < ArraySize(ts); j++) {
          Position_Model t = ts[j];

          if (m.price_open - t.price_exit > 0) {
            m.price_exit = t.price_exit;

            Array::remove(ts, j);
          }
        }

        Array::add(ps, m);
      }

      Array::copy(ios, ps);
    }
  };

public:
  static void configure(Model &io) {
    io.callback.is_valid = Grid_Percent::is_valid;
    io.task.indicate = NULL;
    io.task.calculate = Grid_Percent::calculate;
    io.task.produce = Grid_Percent::produce;
    io.task.update = Grid_Percent::update;
  }

  static ENUM_RESULT calculate(Model &io) {
    io.calculation.expiry = Calculator::calculate_expiry(io.calculation.expiry);

    return SUCCESS;
  }

  static ENUM_RESULT produce(Order_Model &outs[], const Model &in) {
    ArrayResize(outs, in.calculation.count);
    Market_Model market = in.market;
    in.api.receive_market(market);

    double price = market.price;
    double price_mod = MathMod(price, in.calculation.gap_a);
    double price_open = price - price_mod;

    for (int i = 0; i < in.calculation.count; i++) {
      Order_Model o = {};

      double price_exit = in.calculation.order_type == BUY ? price_open * 1.02
                                                           : price_open * 0.98;

      double price_stop = in.calculation.order_type == BUY ? price_open * 0.99
                                                           : price_open * 1.01;

      map(o, in.calculation, in.requirement.prefix, price_exit, price_open,
          price_stop);

      outs[i] = o;

      price_open -= in.calculation.gap_a;
    }

    return SUCCESS;
  }

  static ENUM_RESULT update(Model &io) {
    Position_Model ps[];

    Grid_Position_Updater::receive_prefixed_positions(ps, io);

    int c1 = ArraySize(ps);
    int c2 = io.account.position_count;
    io.account.position_count = c1;

    if (c1 == c2)
      return NA;

    Grid_Position_Updater::sort_by_price_open_desc(ps);
    Grid_Position_Updater::update(ps, io.calculation);

    return API_Service_Updater::update(ps, io.api);
  }

  static bool is_valid(const Validation_Model &in) {
    return in.name == SUCCESS && in.order_existence == SUCCESS &&
           in.position_existence == SUCCESS &&
           in.price_open_with_max == SUCCESS &&
           in.price_open_with_min == SUCCESS &&
           in.price_open_with_market == SUCCESS &&
           in.volume_with_max == SUCCESS && in.volume_with_min == SUCCESS;
  }
};
