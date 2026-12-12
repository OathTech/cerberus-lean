struct T { const int a[2]; int b; };
struct T t = {{1, 2}, 3};
int main(void) { int *p = t.a; return p[1]; }
