#property script_show_inputs

#include <TPO\TPO_Controller.mqh>

input group "Profile" input(name = "Start Date") datetime in_date_begin =
    // clang-format off
    D'2025-10-06';
// clang-format on
input(name = "Average Multiplier") double in_average_multiplier = 1.0;
input(name = "Level Gap") double in_gap = 10.0;

void OnStart() {
  Print("======== TPO Calculation =========");

  TPO_Level_Model l_models[];
  TPO_Config config = {};

  config.date_begin = in_date_begin;
  config.average_multiplier = in_average_multiplier;
  config.gap = in_gap;

  TPO_Model t_model = TPO_Controller::calculate(l_models, config);

  TPO_Controller::print(l_models, t_model);
}
