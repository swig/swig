%module python_multi_subinterpreter_b

// Uses the Sub type of python_multi_subinterpreter_a without importing that module
%{
#include "python_multi_subinterpreter.h"
%}
%import "python_multi_subinterpreter.h"

%newobject make_sub_b;
%inline %{
Sub *make_sub_b(int v) { return new Sub(v); }
int sub_value(Sub *s) { return s->v; }
int other_value(Other *o) { return o->v; }
%}
