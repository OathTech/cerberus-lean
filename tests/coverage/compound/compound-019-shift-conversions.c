// Check independent promotions, one evaluation of the count and conversion back.
int main(void) {
    unsigned char byte = 129;
    long long k = 1;
    int result = (byte <<= k++);
    if (k != 2 || result != 2 || byte != 2)
        return 1;

    byte >>= 8LL;
    if (byte != 0)
        return 2;

    unsigned x = 3;
    x <<= 31LL;
    if (x != 2147483648u)
        return 3;

    unsigned long long wide = 1099511627776ULL;
    unsigned char count = 40;
    wide >>= count;
    if (wide != 1)
        return 4;
    return 0;
}
