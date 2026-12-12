const int m[2][2] = {{1, 2}, {3, 4}};
int main(void) { int (*p)[2] = m; return p[1][1]; }
