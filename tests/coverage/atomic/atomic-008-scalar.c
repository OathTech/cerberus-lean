// Null pointers, pointer-to-Boolean and non-integral Boolean conversions.
#include <stdatomic.h>

static _Atomic(int *) p = 0;
static _Atomic(_Bool) tiny = 0.25;

int main(void) {
    int x;
    atomic_bool flag = &x;
    int result = (p == 0) + 2 * tiny + 4 * flag;
    atomic_store(&flag, 0.5);
    result += 8 * flag;
    p = &x;
    atomic_store(&p, 0);
    return result + 16 * (p == 0);
}
