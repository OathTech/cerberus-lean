// Tray 106. Conversion to unsigned char is modulo 256 in this profile.
int main(void) {
    int v = 259;
    _Atomic(unsigned char) a = v;
    return a;
}
