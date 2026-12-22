// Promote the byte to int. A count equal to its promoted width is too large.
int main(void) {
    unsigned char x = 255;
    unsigned long long k = 32;
    x >>= k;
    return x;
}
