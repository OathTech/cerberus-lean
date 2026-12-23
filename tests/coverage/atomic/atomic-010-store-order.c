// C17 7.17.7.1 excludes acquire on a store.
#include <stdatomic.h>

int main(void) {
    atomic_bool a = 0;
    atomic_store_explicit(&a, 2, memory_order_acquire);
    return a;
}
