typedef int row[2];
const row zs[2] = {{1, 2}, {3, 4}};
int main(void) { const int (*p)[2] = zs; const int *q = zs[1]; return p[1][1] + q[0]; }
