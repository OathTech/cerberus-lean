// C17 7.17.7.2 excludes release on a load.
#include <stdatomic.h>

int main(void) {
    atomic_int a = 0;
    return atomic_load_explicit(&a, memory_order_release);
}
