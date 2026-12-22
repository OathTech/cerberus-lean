// Unsigned count, signed left operand. Shifting a negative value left is undefined.
int main(void) {
    int x = -3;
    unsigned k = 1;
    x <<= k;
    return x;
}
