class Array {
public:
  template <typename T> static int add(T &outs[], const T &in) {
    int count = ArrayResize(outs, ArraySize(outs) + 1);
    outs[count - 1] = in;

    return count;
  }

  template <typename T> static int copy(T &outs[], const T &ins[]) {
    int count = ArraySize(ins);

    ArrayResize(outs, count);

    for (int i = 0; i < count; i++)
      outs[i] = ins[i];

    return count;
  }

  template <typename T> static int remove(T &ios[], const int index) {
    T ts[];

    for (int i = 0; i < ArraySize(ios); i++) {
      if (i == index)
        continue;
      add(ts, ios[i]);
    }

    return copy(ios, ts);
  }

  template <typename T> static int reverse(T &ios[]) {
    T ts[];

    int c = ArrayResize(ts, ArraySize(ios));

    for (int i = 0, j = c - 1; i < c; i++, j--) {
      ts[i] = ios[j];
    }

    return copy(ios, ts);
  }

  template <typename T> static bool does_contain(T &outs[], const T &in) {
    for (int i = 0; i < ArraySize(outs); i++) {
      if (outs[i] == in)
        return true;
    }

    return false;
  }
};
