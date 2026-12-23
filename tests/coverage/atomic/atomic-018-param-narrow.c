// Narrow the value before storing it in the unsigned char parameter.
static int low(_Atomic(unsigned char) x) { return x; }

int main(void) {
    _Atomic(int) y = 0;
    return low(y = 259);
}
