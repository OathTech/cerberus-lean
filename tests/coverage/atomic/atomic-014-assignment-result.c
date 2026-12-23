// The value of an atomic assignment has the corresponding non-atomic type.
int main(void) {
    _Atomic(_Bool) b = 0;
    int selected = _Generic((b = 2), _Bool: 1, default: 0);
    int v = 256;
    int result = (b = v);
    return 100 * selected + 10 * result + b;
}
