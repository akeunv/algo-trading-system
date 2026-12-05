#include <Model\Model.mqh>
#include <Model\Validation_Model.mqh>
#include <String\String.mqh>

class Validator {
private:
  static double check_cost(const Calculation_Model &in) {
    double out = 0;

    for (int i = 0; i < in.count; i++) {
      out += i * in.gap_a * in.volume;
    }

    return out;
  }

  static bool does_order_exist(const string name,
                               const API_Service_Model &api) {
    Order_Model ms[];

    api.receive_orders(ms);

    for (int i = 0; i < ArraySize(ms); i++) {
      Order_Model m = ms[i];

      if (m.name == name)
        return true;
    }

    return false;
  }

  static bool does_position_exist(const string name,
                                  const API_Service_Model &api) {
    Position_Model ms[];

    api.receive_positions(ms);

    for (int i = 0; i < ArraySize(ms); i++) {
      Position_Model m = ms[i];

      if (m.name == name)
        return true;
    }

    return false;
  }

  static bool is_valid_cost(const Calculation_Model &calculation,
                            const Requirement_Model &requirement) {
    double cost = check_cost(calculation);

    return 0 < cost && cost <= requirement.cost_max;
  }

  static bool is_valid_name(const string name,
                            const Requirement_Model &requirement) {
    return String::is_null_or_empty(requirement.prefix) == false &&
           String::does_contain(name, requirement.prefix);
  }

  static bool is_valid_position_count(const Requirement_Model &requirement,
                                      const API_Service_Model &api) {
    Order_Model os[];
    Position_Model ps[];
    int oc = 0;
    int pc = 0;

    api.receive_orders(os);
    api.receive_positions(ps);

    for (int i = 0; i < ArraySize(os); i++) {
      Order_Model m = os[i];

      if (String::does_contain(m.name, requirement.prefix))
        oc++;
    }

    for (int i = 0; i < ArraySize(ps); i++) {
      Position_Model m = ps[i];

      if (String::does_contain(m.name, requirement.prefix))
        pc++;
    }

    return oc + pc < requirement.position_count_max;
  }

  static bool
  is_valid_price_open_with_max(const Order_Model &order,
                               const Requirement_Model &requirement) {
    return order.price_open <= requirement.price_max;
  }

  static bool
  is_valid_price_open_with_min(const Order_Model &order,
                               const Requirement_Model &requirement) {
    return order.price_open >= requirement.price_min;
  }

  static bool is_valid_price_open_with_market(const Order_Model &order,
                                              const ENUM_TYPE_ORDER order_type,
                                              const double market_price) {
    if (order_type == BUY)
      return is_valid_price_open_with_market_for_buy(order, market_price);

    return is_valid_price_open_with_market_for_sell(order, market_price);
  }

  static bool
  is_valid_price_open_with_market_for_buy(const Order_Model &order,
                                          const double market_price) {
    return order.price_open > 0 && order.price_open < market_price;
  }

  static bool
  is_valid_price_open_with_market_for_sell(const Order_Model &order,
                                           const double market_price) {
    return order.price_open > 0 && order.price_open > market_price;
  }

  static bool is_valid_volume_with_max(const Order_Model &order,
                                       const Requirement_Model &requirement) {
    return order.volume <= requirement.volume_max;
  }

  static bool is_valid_volume_with_min(const Order_Model &order,
                                       const Requirement_Model &requirement) {
    return order.volume >= requirement.volume_min;
  }

protected:
  static ENUM_RESULT validate_cost(const Model &in) {
    if (in.requirement.cost_max == NULL)
      return UNDEFINED;

    return is_valid_cost(in.calculation, in.requirement) ? SUCCESS : FAIL;
  }

  static ENUM_RESULT validate_name(const Model &in) {
    return is_valid_name(in.order.name, in.requirement) ? SUCCESS : FAIL;
  }

  static ENUM_RESULT validate_order_existence(const Model &in) {
    return does_order_exist(in.order.name, in.api) == false ? SUCCESS : FAIL;
  }

  static ENUM_RESULT validate_position_existence(const Model &in) {
    return does_position_exist(in.order.name, in.api) == false ? SUCCESS : FAIL;
  }

  static ENUM_RESULT validate_position_count_max(const Model &in) {
    if (in.requirement.position_count_max == NULL)
      return UNDEFINED;

    return is_valid_position_count(in.requirement, in.api) ? SUCCESS : FAIL;
  }

  static ENUM_RESULT validate_price_open_with_max(const Model &in) {
    if (in.requirement.price_max == NULL)
      return UNDEFINED;

    return is_valid_price_open_with_max(in.order, in.requirement) ? SUCCESS
                                                                  : FAIL;
  }

  static ENUM_RESULT validate_price_open_with_min(const Model &in) {
    if (in.requirement.price_min == NULL)
      return UNDEFINED;

    return is_valid_price_open_with_min(in.order, in.requirement) ? SUCCESS
                                                                  : FAIL;
  }

  static ENUM_RESULT validate_price_open_with_market(const Model &in) {
    return is_valid_price_open_with_market(in.order, in.calculation.order_type,
                                           in.market.price)
               ? SUCCESS
               : FAIL;
  }

  // The trend checks run once per round in the indicate task of the strategy
  // that needs them (Grid_Trend). Without that task both stay UNDEFINED.
  static ENUM_RESULT validate_trend_candle(const Model &in) {
    return in.indication.trend_candle;
  }

  static ENUM_RESULT validate_trend_ma(const Model &in) {
    return in.indication.trend_ma;
  }

  static ENUM_RESULT validate_volume_with_max(const Model &in) {
    if (in.requirement.volume_max == NULL)
      return UNDEFINED;

    return is_valid_volume_with_max(in.order, in.requirement) ? SUCCESS : FAIL;
  }

  static ENUM_RESULT validate_volume_with_min(const Model &in) {
    if (in.requirement.volume_min == NULL)
      return UNDEFINED;

    return is_valid_volume_with_min(in.order, in.requirement) ? SUCCESS : FAIL;
  }

  static void validate(Model &io) {
    io.validation.cost = validate_cost(io);
    io.validation.name = validate_name(io);
    io.validation.order_existence = validate_order_existence(io);
    io.validation.position_count_max = validate_position_count_max(io);
    io.validation.position_existence = validate_position_existence(io);
    io.validation.price_open_with_max = validate_price_open_with_max(io);
    io.validation.price_open_with_min = validate_price_open_with_min(io);
    io.validation.price_open_with_market = validate_price_open_with_market(io);
    io.validation.trend_candle = validate_trend_candle(io);
    io.validation.trend_ma = validate_trend_ma(io);
    io.validation.volume_with_max = validate_volume_with_max(io);
    io.validation.volume_with_min = validate_volume_with_min(io);

    io.order.valid = io.callback.is_valid(io.validation);
  }

public:
  // Reads the market price once for all orders. Fails without checking the
  // orders when the price is not above 0 (the terminal could not read it).
  static ENUM_RESULT validate(Validation_Model &outs[], Order_Model &ios[],
                              Model &io) {
    ArrayResize(outs, 0);

    if (ArraySize(ios) == 0)
      return SUCCESS;

    io.api.receive_market(io.market);

    if (io.market.price <= 0)
      return FAIL;

    int c = ArrayResize(outs, (ArraySize(ios)));

    for (int i = 0; i < c; i++) {
      io.order = ios[i];

      validate(io);

      ios[i] = io.order;
      outs[i] = io.validation;
    }

    return SUCCESS;
  }
};
