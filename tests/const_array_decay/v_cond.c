const int ys[2] = {1, 2};
int xs[2] = {3, 4};
int main(void) { int c = 1; int *p = c ? ys : xs; return p[1]; }
