const int m[2][2] = {{1, 2}, {3, 4}};
int main(void) { const int (*p)[2] = m; const int *q = m[1]; return p[1][1] + q[0]; }
