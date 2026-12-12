const int ys[2] = {1, 2};
int main(void) { const int (*p)[2] = &ys; return (*p)[1]; }
