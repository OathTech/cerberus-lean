// The selective offsetof reader still needs the representation of E.
#include <stddef.h>

enum E { first, second };
struct S { char c; enum E e; char t; };

enum { t_off = offsetof(struct S, t) };
int main(void) {
    return t_off == offsetof(struct S, t) ? t_off : 0;
}
