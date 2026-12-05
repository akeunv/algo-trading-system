struct Test_Config {
  string name;
  bool detail;

  Test_Config(string config_name, bool show_detail = false) {
    name = config_name;
    detail = show_detail;
  }
};
