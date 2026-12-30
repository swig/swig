%module r_number_pointers

// Pointers to numbers only take a pointer, unless the array typemaps, which also take a vector, are applied to them

%include <cpointer.i>
%pointer_functions(int, intp);

%{
#include <stdlib.h>
%}

%inline %{
struct Numbers {
  int *ints;
  const double *doubles;
  Numbers() : ints(0), doubles(0) {}
  int first_int() { return ints ? ints[0] : -1; }
  double first_double() { return doubles ? doubles[0] : -1; }
};

int *global_ints = 0;
int first_global_int() { return global_ints ? global_ints[0] : -1; }

int *malloc_int(int value) {
  int *p = (int *)malloc(sizeof(int));
  *p = value;
  return p;
}
void user_free(int *p) { free(p); }

double *static_double() { static double d = 2.5; return &d; }
float *static_float() { static float f = 1.5; return &f; }
size_t *static_size() { static size_t s = 4; return &s; }

int read_int(int *p) { return p ? *p : -1; }
int read_const_int(const int *p) { return p ? *p : -1; }
double read_double(double *p) { return *p; }
double read_float(float *p) { return *p; }
int read_size(size_t *p) { return (int)*p; }

int sum_int_array(int v[], int n) { int sum = 0; for (int i = 0; i < n; i++) sum += v[i]; return sum; }
double sum_double_array(double v[], int n) { double sum = 0; for (int i = 0; i < n; i++) sum += v[i]; return sum; }

const char *over_pointer(int) { return "int"; }
const char *over_pointer(int *) { return "int *"; }
const char *over_int_array(int) { return "int"; }
const char *over_int_array(int []) { return "int []"; }
const char *over_double_array(double) { return "double"; }
const char *over_double_array(double []) { return "double []"; }
%}

// Named parameters only
%apply int[] { int *values };
%apply double[] { const double *weights };

%inline %{
double weighted_sum(int *values, const double *weights, int n) {
  double sum = 0;
  for (int i = 0; i < n; i++)
    sum += values[i] * weights[i];
  return sum;
}
int read_other_int(int *other) { return *other; }
%}

// All pointers to numbers, as documented in R.html
%apply int[] {
  signed char *, unsigned char *,
  short *, signed short *, unsigned short *,
  int *, signed int *, unsigned int *,
  long *, signed long *, unsigned long *,
  long long *, signed long long *, unsigned long long *,
  size_t *, std::size_t *, ptrdiff_t *, std::ptrdiff_t *
};
%apply double[] { float *, double * };

%{
#include <cstddef>
template<typename T> double sum_all(T *v, int n) {
  double sum = 0;
  for (int i = 0; i < n; i++)
    sum += (double)v[i];
  return sum;
}
%}

%define SUM(NAME, TYPE)
%inline %{
double sum_##NAME(TYPE *v, int n) { return sum_all(v, n); }
double sum_const_##NAME(const TYPE *v, int n) { return sum_all(v, n); }
%}
%enddef

SUM(schar, signed char)
SUM(uchar, unsigned char)
SUM(short, short)
SUM(sshort, signed short)
SUM(ushort, unsigned short)
SUM(int, int)
SUM(sint, signed int)
SUM(uint, unsigned int)
SUM(long, long)
SUM(slong, signed long)
SUM(ulong, unsigned long)
SUM(llong, long long)
SUM(sllong, signed long long)
SUM(ullong, unsigned long long)
SUM(size, size_t)
SUM(stdsize, std::size_t)
SUM(ptrdiff, ptrdiff_t)
SUM(stdptrdiff, std::ptrdiff_t)
SUM(float, float)
SUM(double, double)
