// Numeric and named orders must be checked only if the operation executes.
#include <stdatomic.h>

int main(void) {
    atomic_int a = 0;
    if (0) {
        atomic_store_explicit(&a, 1, 2);
        atomic_store_explicit(&a, 1, memory_order_acquire);
    }
    return sizeof(atomic_load_explicit(&a, memory_order_release)) == sizeof(int);
}
