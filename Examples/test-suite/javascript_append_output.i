%module javascript_append_output

%include <typemaps.i>

// Bug 1: $isvoidresult in getters with argout typemaps.
// This typemap is used in the getter for 'x' of 'Foo'.
%typemap(argout, fragment=SWIG_From_frag(int)) Foo *self {
  %append_output(SWIG_From(int)(1));
}

%typemap(out, numoutputs=0) SuppressedErr ""

%typemap(argout, fragment=SWIG_From_frag(int)) Bar *self {
  %append_output(SWIG_From(int)(2));
}

// Bug 2: undefined first output followed by another output
%typemap(in, numinputs=0) const char **OUT_STR ($*1_ltype temp = 0) {
  $1 = &temp;
}
%typemap(argout, fragment="SWIG_FromCharPtr") const char **OUT_STR {
  %append_output(SWIG_FromCharPtr(*$1));
}

// Bug 3: array first output or array return value followed by another output
%typemap(in) int *PASS_ARRAY {
  $1 = 0;
}
%typemap(argout) int *PASS_ARRAY {
  %append_output($input);
}

%typemap(out, fragment=SWIG_From_frag(int)) ArrayReturn {
#if defined(SWIG_JAVASCRIPT_JSC)
  JSValueRef elems[3];
  elems[0] = SWIG_From(int)(1);
  elems[1] = SWIG_From(int)(2);
  elems[2] = SWIG_From(int)(3);
  $result = JSObjectMakeArray(context, 3, elems, 0);
#elif defined(SWIG_JAVASCRIPT_V8)
  SWIGV8_ARRAY arr = SWIGV8_ARRAY_NEW(3);
  SWIGV8_ARRAY_SET(arr, 0, SWIG_From(int)(1));
  SWIGV8_ARRAY_SET(arr, 1, SWIG_From(int)(2));
  SWIGV8_ARRAY_SET(arr, 2, SWIG_From(int)(3));
  $result = arr;
#elif defined(SWIG_JAVASCRIPT_NAPI)
  Napi::Array arr = Napi::Array::New(env, 3);
  arr.Set(static_cast<uint32_t>(0), SWIG_From(int)(1));
  arr.Set(static_cast<uint32_t>(1), SWIG_From(int)(2));
  arr.Set(static_cast<uint32_t>(2), SWIG_From(int)(3));
  $result = arr;
#endif
}

// Bug 4: numoutputs=0 out typemap initializes $result to undefined before argout runs
%typemap(in, numinputs=0) int *CHECK_RESULT_UNDEFINED (int temp = 0) {
  $1 = &temp;
}
%typemap(argout, fragment=SWIG_From_frag(int)) int *CHECK_RESULT_UNDEFINED {
#if defined(SWIG_JAVASCRIPT_JSC)
  int ok = ($result != NULL && JSValueIsUndefined(context, $result));
#elif defined(SWIG_JAVASCRIPT_V8)
  int ok = (!$result.IsEmpty() && $result->IsUndefined());
#elif defined(SWIG_JAVASCRIPT_NAPI)
  int ok = (!$result.IsEmpty() && $result.IsUndefined());
#endif
  %append_output(SWIG_From(int)(ok));
}

%apply int *OUTPUT { int *out1, int *out2 };

%inline %{
typedef int SuppressedErr;
typedef int ArrayReturn;

struct Foo {
  int x;
};

struct Bar {
  SuppressedErr err;
};

void lookup(int key, const char **OUT_STR, int *out1) {
  if (key == 0) {
    *OUT_STR = NULL;
    *out1 = -1;
  } else {
    *OUT_STR = "found";
    *out1 = key;
  }
}

void lookup_one(const char **OUT_STR) {
  *OUT_STR = NULL;
}

void array_only(int *PASS_ARRAY) {
}

void array_and_int(int *PASS_ARRAY, int *out1) {
  *out1 = 11;
}

void array_and_two_ints(int *PASS_ARRAY, int *out1, int *out2) {
  *out1 = 11;
  *out2 = 12;
}

ArrayReturn ret_array_and_int(int *out1) {
  *out1 = 11;
  return 0;
}

ArrayReturn ret_array_and_two_ints(int *out1, int *out2) {
  *out1 = 11;
  *out2 = 12;
  return 0;
}

SuppressedErr check_suppressed_result(int *CHECK_RESULT_UNDEFINED) {
  return 0;
}
%}
