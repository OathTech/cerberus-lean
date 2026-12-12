const int ys[2] = {1, 2};
int main(void) { *(int *)ys = 3; return ys[0]; }
