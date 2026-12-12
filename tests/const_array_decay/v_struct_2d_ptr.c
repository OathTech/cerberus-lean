struct S { int a[2][2]; };
int main(void) { struct S t; t.a[1][1] = 4; const struct S *s = &t; int (*p)[2] = s->a; return p[1][1]; }
