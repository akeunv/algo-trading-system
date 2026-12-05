#include <Collection\Array.mqh>
#include <Test\Test.mqh>

class Array_Test {
private:
  struct Sample_Model {
    int number;
    string name;
  };

  static Sample_Model init_model(const int number) {
    Sample_Model out = {};

    out.name = StringFormat("Name %d", number);
    out.number = number;

    return out;
  }

  static void set_copied(Sample_Model &outs1[], Sample_Model &outs2[],
                         const int count) {
    for (int i = 0; i < count; i++)
      Array::add(outs2, init_model(i));

    Array::copy(outs1, outs2);
  }

protected:
  static Test_Result *test_copy_object_count_true() {
    Sample_Model ms1[];
    Sample_Model ms2[];
    const int count = 10000;

    set_copied(ms1, ms2, count);

    return Test::assert(ArraySize(ms2), count, "test_copy_object_count_true");
  }

  static Test_Result *test_copy_object_member_true() {
    Sample_Model ms1[];
    Sample_Model ms2[];
    const int count = 10000;

    set_copied(ms1, ms2, count);

    bool r = true;
    for (int i = 0; i < count; i++) {
      if (ms1[i].name != ms2[i].name)
        r = false;
    }

    return Test::assert(r, true, "test_copy_object_member_true");
  }

  static Test_Result *test_does_contain_int_true() {
    int items[] = {1, 2, 3, 4, 5};
    int item = 5;
    bool result = Array::does_contain(items, item);

    return Test::assert(result, true, "test_does_contain_int_true");
  }

  static Test_Result *test_does_contain_int_false() {
    int items[] = {1, 2, 3, 4, 5};
    int item = 6;
    bool result = Array::does_contain(items, item);

    return Test::assert(result, false, "test_does_contain_int_false");
  }

  static Test_Result *test_does_contain_string_true() {
    string items[] = {"A", "B", "C", "D", "E"};
    string item = "C";
    bool result = Array::does_contain(items, item);

    return Test::assert(result, true, "test_does_contain_string_true");
  }

  static Test_Result *test_does_contain_string_false() {
    string items[] = {"A", "B", "C", "D", "E"};
    string item = "F";
    bool result = Array::does_contain(items, item);

    return Test::assert(result, false, "test_does_contain_string_false");
  }

  static Test_Result *test_remove_object_count_true() {
    Sample_Model ms[];
    const int c = 10000;

    ArrayResize(ms, c);

    for (int i = 0; i < c; i++)
      ms[i] = init_model(i);

    Array::remove(ms, 999);

    return Test::assert(ArraySize(ms), c - 1, "test_remove_object_count_true");
  }

  static Test_Result *test_reverse_object_count() {
    Sample_Model ms[];
    const int c = 10000;

    ArrayResize(ms, c);

    for (int i = 0; i < c; i++)
      ms[i] = init_model(i);

    Array::reverse(ms);

    return Test::assert(ArraySize(ms), c, "test_reverse_object_count");
  }

  static Test_Result *test_reverse_object_fst_index() {
    Sample_Model ms[];
    const int c = 10000;

    ArrayResize(ms, c);

    for (int i = 0; i < c; i++)
      ms[i] = init_model(i);

    Array::reverse(ms);

    return Test::assert(ms[0].number, 9999, "test_reverse_object_fst_index");
  }

  static Test_Result *test_reverse_object_lst_index() {
    Sample_Model ms[];
    const int c = 10000;

    ArrayResize(ms, c);

    for (int i = 0; i < c; i++)
      ms[i] = init_model(i);

    Array::reverse(ms);

    return Test::assert(ms[c - 1].number, 0, "test_reverse_object_lst_index");
  }

public:
  static Test_Result *run(bool detail = false) {
    Test_Result::Function tests[] = {
        test_copy_object_count_true,   test_copy_object_member_true,

        test_does_contain_int_true,    test_does_contain_int_false,
        test_does_contain_string_true, test_does_contain_string_false,

        test_remove_object_count_true,

        test_reverse_object_count,     test_reverse_object_fst_index,
        test_reverse_object_lst_index};

    return Test::run(tests, Test_Config("Array Test", detail));
  }
};
