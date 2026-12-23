// A floating value outside unsigned-char range does not wrap.
int main(void) {
    double v = 259.0;
    _Atomic(unsigned char) a = v;
    return a;
}
