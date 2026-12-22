// The shift is performed on unsigned int even with a long long count.
int main(void) {
    unsigned x = 200;
    long long k = 40;
    x <<= k;
    return x;
}
