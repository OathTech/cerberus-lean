typedef int row[2];
const row zs[2] = {{1, 2}, {3, 4}};
int main(void) { int (*p)[2] = zs; return p[1][1]; }
