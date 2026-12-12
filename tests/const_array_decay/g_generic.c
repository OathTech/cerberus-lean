const int ys[2] = {1, 2};
int main(void) { return _Generic(ys, const int *: 1, int *: 2, default: 3); }
