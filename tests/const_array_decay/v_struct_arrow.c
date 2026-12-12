struct S { int a[2]; };
const struct S s = {{1, 2}};
int main(void) { const struct S *ps = &s; int *p = ps->a; return p[1]; }
