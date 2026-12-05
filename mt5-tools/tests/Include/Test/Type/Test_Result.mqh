class Test_Result {
public:
  typedef Test_Result *(*Function)();

  string message;
  bool passed;

  Test_Result() {
    message = NULL;
    passed = false;
  }

  Test_Result(bool is_passed, string text = NULL) {
    message = text;
    passed = is_passed;
  }

  static Test_Result *process(Function ptr) {
    if (ptr == NULL)
      return NULL;
    return ptr();
  }
};
