const int ys[2] = {1, 2};
int g(const int *q) { return q[1]; }
int main(void) { return g(ys); }
