// A conditional pointer collects qualifiers from both arms, even an unselected arm.
#include <stdatomic.h>

int main(void) {
    atomic_bool b = 0;
    const atomic_bool *p = &b;
    volatile atomic_bool *q = &b;
    int first = _Generic((1 ? &b : p), const atomic_bool *: 1, default: 0);
    int second = _Generic((1 ? p : &b), const atomic_bool *: 1, default: 0);
    int both = _Generic((0 ? p : q), const volatile atomic_bool *: 1, default: 0);
    return 100 * first + 10 * second + both;
}
