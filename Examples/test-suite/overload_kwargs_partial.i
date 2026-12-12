%module overload_kwargs_partial

// Only the first overload requests kwargs, so kwargs dispatch stays disabled
// for the whole chain with warning 511 and positional dispatch is used.
%feature("kwargs");

%inline %{
int pkfoo(int x) { return x; }
%}

%feature("kwargs", "0") pkfoo;

%inline %{
int pkfoo(int x, int y) { return x + y; }
%}
