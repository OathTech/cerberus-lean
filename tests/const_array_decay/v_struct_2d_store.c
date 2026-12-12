struct S { int a[2][2]; };
int main(void) { struct S t; t.a[1][1] = 4; const struct S *s = &t; s->a[1][1] = 2; return 0; }
