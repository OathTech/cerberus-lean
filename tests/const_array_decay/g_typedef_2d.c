typedef int row[2];
const row zs[2] = {{1, 2}, {3, 4}};
int f(const int (*p)[2]) { return p[1][0]; }
int main(void) { return f(zs) + _Generic(zs, const int (*)[2]: 1, int (*)[2]: 2, default: 3); }
