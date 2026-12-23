// Array and aggregate element conversion, and identity for struct values.
#include <stdatomic.h>

struct S { int x; };
struct T { atomic_uchar y; };

int main(void) {
    int v = 259;
    struct T t = {v};
    atomic_bool a[] = {v};
    struct S s = {3};
    _Atomic(struct S) b;
    atomic_store(&b, s);
    struct S copy = atomic_load(&b);
    return t.y + a[0] + copy.x;
}
