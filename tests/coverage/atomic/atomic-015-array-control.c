// A direct array member keeps the qualifiers inherited from its base.
#include <stdatomic.h>

struct S { atomic_bool v[1]; };
int main(void) {
    struct S s = {{0}};
    volatile struct S *writer = &s;
    const struct S *reader = &s;
    int two = 2;
    atomic_store(writer->v, two);
    int readable = _Generic(reader->v, const atomic_bool *: 1, default: 0);
    int writable = _Generic(writer->v, volatile atomic_bool *: 1, default: 0);
    return 100 * atomic_load(reader->v) + 10 * readable + writable;
}
