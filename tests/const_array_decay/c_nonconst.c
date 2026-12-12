int xs[2] = {1, 2};
int main(void) { int *p = xs; *p = 5; xs[1] += 1; return xs[0] + xs[1]; }
