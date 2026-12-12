const int zs[2][2] = {{1, 2}, {3, 4}};
int main(void) { const int (*p)[2] = zs; return p[1][1]; }
