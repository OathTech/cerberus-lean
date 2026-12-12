struct S { int a[2]; };
const struct S s = {{1, 2}};
int main(void) { const int *p = s.a; return p[1] + s.a[0]; }
