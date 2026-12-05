namespace Memory {
namespace Pointer {
template <typename T> void remove(T *&pointers[]) {
  for (int i = 0; i < ArraySize(pointers); i++) {
    delete pointers[i];
  }
}
} // namespace Pointer
} // namespace Memory
