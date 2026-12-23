// Conversion is required when returning, even if the result is discarded.
static _Atomic(int) convert(void) {
    _Atomic(double) y = 0;
    return y = 1e40;
}

int main(void) {
    convert();
    return 0;
}
