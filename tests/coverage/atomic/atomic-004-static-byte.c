// Check static initialization separately from the automatic declaration.
static _Atomic(unsigned char) byte = -1;
int main(void) {
    return byte;
}
