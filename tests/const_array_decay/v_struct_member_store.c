struct S { int a[2]; };
const struct S s = {{1, 2}};
int main(void) { s.a[0] = 3; return s.a[0]; }
