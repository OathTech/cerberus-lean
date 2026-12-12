const int ys[2] = {1, 2};
int *f(void) { return ys; }
int main(void) { return f()[1]; }
