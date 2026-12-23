// Both arguments are evaluated once, with conversion and release order.
#include <stdatomic.h>

int main(void) {
    atomic_uchar a = 0;
    int i = 0, v = 259;
    atomic_store_explicit((i++, &a), v++, memory_order_release);
    return 10 * i + (v == 260) * 20 + atomic_load_explicit(&a, memory_order_acquire);
}
