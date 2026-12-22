// Use the implementation's signed right shift even with an unsigned count.
int main(void) {
    int x = -3;
    unsigned k = 1;
    x >>= k;
    return x;
}
