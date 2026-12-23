// The controlling expressions are unevaluated. Only their value types count.
int main(void) {
    _Atomic(_Bool) b = 0;
    _Atomic(int) i = 3, j = 4;
    int a = _Generic((b = 2), _Bool: 1, default: 0);
    int p = _Generic(i++, int: 1, default: 0);
    int q = _Generic(j--, int: 1, default: 0);
    if (b || i != 3 || j != 4)
        return 0;
    return 100 * a + 10 * p + q;
}
