// Keep the negative-count check before the width check.
int main(void) {
    int x = 200;
    long long k = -1;
    x >>= k;
    return x;
}
