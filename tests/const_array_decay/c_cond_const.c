const int ys[2] = {1, 2};
int xs[2] = {3, 4};
int main(void) { int c = 0; const int *p = c ? ys : xs; return p[1]; }
