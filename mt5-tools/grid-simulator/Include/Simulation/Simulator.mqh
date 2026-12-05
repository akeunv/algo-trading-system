#include <Collection\Array.mqh>
#include <Engine\Task_Runner.mqh>
#include <Format\Currency_Format.mqh>
#include <Model\Simulation_Model.mqh>

class Simulator {
private:
  class Simulated_Broker {
  public:
    static bool send(const MqlTradeRequest &in) {
      Order_Model o = {};

      map(o, in);

      Array::add(orders, o);

      return true;
    }

    static void receive(Order_Model &outs[]) { Array::copy(outs, orders); }

    static void receive(Position_Model &outs[]) {
      Array::copy(outs, positions);
    }

    static void receive(Market_Model &io) {}

    static void update(const Position_Model &in) {
      for (int i = 0; i < ArraySize(positions); i++) {
        if (positions[i].name == in.name) {
          map(positions[i], in);
          break;
        }
      }
    }
  };

  static bool is_winning(const double price_market, const double price_open) {
    return price_market >= price_open;
  }

  static void map(Order_Model &out, const MqlTradeRequest &in) {
    out.name = in.comment;
    out.price_exit = in.tp;
    out.price_open = in.price;
    out.volume = in.volume;
  }

  static void map(Position_Model &out, const Order_Model &in) {
    out.name = in.name;
    out.price_exit = in.price_exit;
    out.price_open = in.price_open;
    out.volume = in.volume;
  }

  static void map(Position_Model &out, const Position_Model &in) {
    out.name = in.name;
    out.price_exit = in.price_exit;
    out.price_open = in.price_open;
    out.volume = in.volume;
  }

protected:
  static void calculate_unrealized(Simulation_Model &io, const Model &in) {
    double s = 0.0;
    int c = ArraySize(positions);

    for (int i = 0; i < c; i++) {
      Position_Model m = positions[i];
      double p = (in.market.price - m.price_open) * m.volume;
      s += p;
    }

    io.unrealized = s;
    io.unrealized_low = MathMin(io.unrealized_low, s);
  }

  static void conclude(Order_Model &ios1[], Position_Model &ios2[],
                       const Candle_Model &in) {
    for (int i = 0; i < ArraySize(ios1); i++) {
      Order_Model o = ios1[i];
      Position_Model p = {};

      if (o.price_open >= in.o.l) {
        map(p, o);
        Array::remove(ios1, i);
        Array::add(ios2, p);
        i--;
      }
    }
  }

  static void conclude(Position_Model &ios[], Simulation_Model &io,
                       const Candle_Model &in) {
    for (int i = 0; i < ArraySize(ios); i++) {
      Position_Model m = ios[i];

      if (m.price_exit <= in.o.h) {
        double p = (m.price_exit - m.price_open) * m.volume;
        io.balance += p;

        Array::remove(ios, i);
        i--;
      }
    }
  }

  static void overwrite(Model &io) {
    io.api.receive_market = Simulated_Broker::receive;
    io.api.receive_orders = Simulated_Broker::receive;
    io.api.receive_positions = Simulated_Broker::receive;
    io.api.send = Simulated_Broker::send;
    io.api.update = Simulated_Broker::update;
  }

  static void print(const Model &in1, const Simulation_Model &in2) {
    PrintFormat(
        "[%s] [%s] [%s] [%s] [GA: %.2f] [GD: %.2f] [ED: %.2f] | %12s | %12s | "
        "%12s | POS: (%03d / %03d) | ORD: %d | %12s",
        in2.symbol, (string)in2.candle.o.t,
        EnumToString(in1.operation.update_mode), EnumToString(in2.timeframe),
        in1.calculation.gap_a, in1.calculation.gap_d,
        in1.requirement.exit_distance,
        StringFormat("BLC:  %8s", Currency_Format::form(in2.balance, 2)),
        StringFormat("URZ:  %8s", Currency_Format::form(in2.unrealized, 2)),
        StringFormat("LOW:  %8s", Currency_Format::form(in2.unrealized_low, 2)),
        in2.position_count_winning, in2.position_count_total, ArraySize(orders),
        StringFormat("CLS:  %8s", Currency_Format::form(in2.candle.o.c, 2)));
  }

  static void print(const Simulation_Model &in) {
    PrintFormat(
        "[%s] [%s] [%s] [ED: %.2f] | %16s | %16s | %16s | POS: (%03d / %03d)",
        in.symbol, EnumToString(in.update_mode), EnumToString(in.timeframe),
        in.exit_distance,
        StringFormat("BLC:   %10s", Currency_Format::form(in.balance, 2)),
        StringFormat("URZ:   %10s", Currency_Format::form(in.unrealized, 2)),
        StringFormat("LOW:   %10s",
                     Currency_Format::form(in.unrealized_low, 2)),
        in.position_count_winning, in.position_count_total);
  }

  static void reset(Order_Model &ios1[], Position_Model &ios2[]) {
    ArrayResize(ios1, 0);
    ArrayResize(ios2, 0);
  }

  static void set_count(Simulation_Model &io, const Model &in) {
    int c = ArraySize(positions);
    int l = 0;
    int w = 0;

    for (int i = 0; i < c; i++) {
      Position_Model m = positions[i];

      if (is_winning(in.market.price, m.price_open))
        w++;
      else
        l++;
    }

    io.position_count_total = c;
    io.position_count_losing = l;
    io.position_count_winning = w;
  }

  static void update(Simulation_Model &io, const Model &in) {
    calculate_unrealized(io, in);
    set_count(io, in);
  }

public:
  static Order_Model orders[];
  static Position_Model positions[];

  static void simulate(Model &io1, Simulation_Model &io2,
                       const Candle_Model &ins[]) {
    Order_Model os[];
    Position_Model ps[];

    overwrite(io1);
    reset(orders, positions);

    for (int i = 0; i < ArraySize(ins); i++) {
      io2.candle = ins[i];

      io1.market.price = io2.candle.o.o;
      io1.api.at = io2.candle.o.t;

      Task_Runner::run(io1);

      conclude(orders, positions, io2.candle);
      conclude(positions, io2, io2.candle);

      io1.market.price = io2.candle.o.c;

      update(io2, io1);
      print(io1, io2);

      Sleep(io2.interval_ms);
    }

    io1.api.at = NULL;
  }
};

Order_Model Simulator::orders[];
Position_Model Simulator::positions[];
