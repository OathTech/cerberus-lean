void f(const int a[2]) { }
int main(void) { const int ys[2] = {1,2}; int xs[2] = {0,0}; f(ys); f(xs); return xs[0] + ys[1]; }
