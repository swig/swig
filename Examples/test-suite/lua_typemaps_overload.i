%module lua_typemaps_overload

%include <typemaps.i>

%inline %{
struct OverloadFoo {
  int a;
};

const char *over(int *INPUT) { return "over(int *INPUT)"; }
const char *over(OverloadFoo *f) { return "over(OverloadFoo *)"; }

const char *over_ref(int &INPUT) { return "over_ref(int &INPUT)"; }
const char *over_ref(OverloadFoo *f) { return "over_ref(OverloadFoo *)"; }

const char *over_const(const int *INPUT) { return "over_const(const int *INPUT)"; }
const char *over_const(OverloadFoo *f) { return "over_const(OverloadFoo *)"; }

const char *over_bool(bool *INPUT) { return "over_bool(bool *INPUT)"; }
const char *over_bool(OverloadFoo *f) { return "over_bool(OverloadFoo *)"; }

void over_inout(int *INOUT) { *INOUT *= 2; }
void over_inout(OverloadFoo *f) {}
%}
