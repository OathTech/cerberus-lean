// Convert both kinds of pointer to _Bool while the local object is live.
static int flag(_Atomic(_Bool) x) { return x; }

int main(void) {
    int a = 0;
    int *ptr = &a;
    int nonnull = flag(ptr);
    int null = flag((void *)0);
    return 10 * nonnull + null;
}
