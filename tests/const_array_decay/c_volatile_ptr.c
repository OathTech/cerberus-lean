volatile int vs[2] = {1, 2};
int main(void) { volatile int *p = vs; return p[1]; }
