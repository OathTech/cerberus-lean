// The short promotes to int. 32768 times 65536 overflows before the store.
int main(void) {
    unsigned short x = 32768;
    long long k = 16;
    x <<= k;
    return x;
}
