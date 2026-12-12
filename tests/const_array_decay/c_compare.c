const int ys[2] = {1, 2};
int main(void) { return (ys == &ys[0]) + (int)(&ys[1] - ys); }
