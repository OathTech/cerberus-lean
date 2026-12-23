// Tray 106. A nonzero integer converts to true before the store.
#include <stdatomic.h>

int main(void) {
    atomic_bool flag = 0;
    int v = 256;
    atomic_store(&flag, v);
    return atomic_load(&flag);
}
