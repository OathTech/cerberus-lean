struct S { int a[2][2]; };
int main(void) { struct S t; t.a[1][1] = 4; t.a[1][0] = 3; const struct S *s = &t; const int (*p)[2] = s->a; const int *q = s->a[1]; return p[1][1] + *q + _Generic(s->a, const int (*)[2]: 1, default: 50) + _Generic(s->a[1], const int *: 1, default: 50); }
