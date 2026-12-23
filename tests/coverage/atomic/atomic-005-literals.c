// Compound literals also use the destination's initialization conversion.
int main(void) {
    int v = 259;
    int w = 2;
    int a = (_Atomic(_Bool)){w};
    int b = (_Atomic(unsigned char)){v};
    int c = (_Bool){w};
    int d = (unsigned char){v};
    return 1000 * a + 100 * b + 10 * c + d;
}
