// A byte encoder can store 2. That still gives the wrong Boolean.
#include <stdatomic.h>

static atomic_bool global = 2;

int main(void) {
    int v = 2;
    atomic_bool local = v;
    atomic_bool stored = 0;
    atomic_store_explicit(&stored, v, memory_order_relaxed);
    return 100 * global + 10 * local + atomic_load_explicit(&stored, memory_order_relaxed);
}
