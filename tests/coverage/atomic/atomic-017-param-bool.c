// Assignment produces an int. The atomic parameter still needs Boolean conversion.
static int flag(_Atomic(_Bool) x) { return x; }

int main(void) {
    _Atomic(int) y = 0;
    return flag(y = 2);
}
