// A long long count cannot widen the promoted int.
int main(void) {
    int x = 200;
    long long k = 40;
    x >>= k;
    return x;
}
