%module python_multi_subinterpreter_c

// Wraps the Other class that python_multi_subinterpreter_b uses, without importing that module
%{
#include "python_multi_subinterpreter.h"
%}
%ignore Sub;
%include "python_multi_subinterpreter.h"

%newobject make_other;
%inline %{
Other *make_other(int v) { return new Other(v); }
%}
