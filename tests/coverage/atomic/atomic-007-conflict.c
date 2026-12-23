// The value conversion must not sequence the call arguments.
#include <stdatomic.h>

int main(void) {
    atomic_uchar a = 0;
    int i = 0;
    atomic_store_explicit((i++, &a), i++, memory_order_relaxed);
    return a;
}
