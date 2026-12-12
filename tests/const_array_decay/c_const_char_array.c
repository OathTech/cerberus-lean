const char s[] = "ab";
int main(void) { const char *p = s; return p[1] + (int)sizeof s; }
