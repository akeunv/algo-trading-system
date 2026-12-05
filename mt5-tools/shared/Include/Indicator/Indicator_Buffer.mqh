class Indicator_Buffer {
public:
  static bool read(const int handle, const int buffer, const int shift,
                   double &out) {
    if (handle == INVALID_HANDLE)
      return false;

    for (int attempt = 0; attempt < 20 && BarsCalculated(handle) <= 0;
         attempt++)
      Sleep(100);

    double values[];

    if (CopyBuffer(handle, buffer, shift, 1, values) < 1)
      return false;

    out = values[0];

    return true;
  }
};
