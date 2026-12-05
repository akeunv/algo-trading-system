#include <Engine\API_Service_Updater.mqh>
#include <Engine\Null_API.mqh>
#include <Test\Test.mqh>

// The exits api.update received, in order.
string api_service_updater_test_exits = "";

class API_Service_Updater_Test : API_Service_Updater {
private:
  static int init(Position_Model &outs[]) {
    int c = 1;

    ArrayResize(outs, c);

    outs[0] = Position_Model();
    outs[0].price_exit = 4790.0;
    outs[0].price_open = 4490.0;
    outs[0].volume = 0.1;

    return c;
  }

  static void record_update(const Position_Model &in) {
    api_service_updater_test_exits += StringFormat("%.1f,", in.price_exit);
  }

protected:
  // update passes each position to api.update once.
  static Test_Result *test_update_each_position() {
    Position_Model ps[];
    Model m = Model();

    init(ps);
    ArrayResize(ps, 2);
    ps[1] = ps[0];
    ps[1].price_exit = 4800.0;
    m.api.update = record_update;
    api_service_updater_test_exits = "";

    ENUM_RESULT r = API_Service_Updater::update(ps, m.api);

    return Test::assert(r == SUCCESS &&
                            api_service_updater_test_exits == "4790.0,4800.0,",
                        true, "test_update_each_position");
  }

  static Test_Result *test_update_success() {
    Position_Model ps[];
    Model m = Model();
    m.api.update = Null_API::update;

    return Test::assert(API_Service_Updater::update(ps, m.api), SUCCESS,
                        "test_update_success");
  }

public:
  static Test_Result *run(const bool detail = false) {
    Test_Result::Function tests[] = {test_update_success,
                                     test_update_each_position};

    return Test::run(tests, Test_Config("API Service Updater Test", detail));
  }
};
