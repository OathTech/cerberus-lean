const int ys[2] = {1, 2};
int main(void) { const int *p = ys; const int *q = 1 ? ys : p; return (ys == p) + (q - ys) + _Generic(ys + 1, const int *: 1, default: 9) + _Generic(*ys, int: 1, default: 9) + _Generic(&*ys, const int *: 1, default: 9); }
