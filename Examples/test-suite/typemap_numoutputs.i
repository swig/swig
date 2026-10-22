%module typemap_numoutputs

// Test the numoutputs attribute on out typemaps and $isvoidresult.

%include "exception.i"
%include "typemaps.i"

// An out typemap that does not return the function return value. The error code is
// turned into an exception instead, so only the argout values are returned.
%typemap(out, numoutputs=0) MyErr ""

%typemap(ret, canthrow=1) MyErr {
  if ($1 != 0) {
    SWIG_exception(SWIG_RuntimeError, "error code");
  }
}

#ifdef VOID_Object
// A user defined out typemap for a void return overrides the one in the typemaps library, which
// declares numoutputs=0. A void function still has no return value for the argout typemaps to
// append to, so a single argout value must not be wrapped in a list.
%typemap(out) void {
  $result = VOID_Object;
}

// A non-void out typemap without numoutputs=0 that sets $result to VOID_Object still contributes
// a return value, so argout values are appended to it.
%typemap(out) VoidMaker {
  $result = VOID_Object;
}
#endif

%apply int *OUTPUT { int *out1, int *out2 };

%inline %{
typedef int MyErr;

MyErr suppressed_two(int code, int *out1, int *out2) { *out1 = 11; *out2 = 12; return code; }
MyErr suppressed_one(int code, int *out1) { *out1 = 11; return code; }
MyErr suppressed_none(int code) { return code; }

void user_void_out(int *out1) { *out1 = 11; }
void user_void_out_two(int *out1, int *out2) { *out1 = 11; *out2 = 12; }
%}

#ifdef VOID_Object
%inline %{
typedef int VoidMaker;

VoidMaker void_maker_none() { return 1; }
VoidMaker void_maker_one(int *out1) { *out1 = 11; return 1; }
VoidMaker void_maker_two(int *out1, int *out2) { *out1 = 11; *out2 = 12; return 1; }
%}
#endif
