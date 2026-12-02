%module python_multi_subinterpreter_a

%{
#include "python_multi_subinterpreter.h"
%}
// Only python_multi_subinterpreter_b and python_multi_subinterpreter_c use Other
%ignore Other;
%include "python_multi_subinterpreter.h"

%newobject make_sub;
%nothread run_in_subinterpreter;

%{
/* Run code in the __main__ module of the current interpreter. Returns 0, or -1 after printing the exception the code raised. */
static int run_code(const char *code, const char *filename) {
  PyObject *main_module = PyImport_AddModule("__main__");
  PyObject *globals = main_module ? PyModule_GetDict(main_module) : NULL;
  PyObject *compiled = globals ? Py_CompileString(code, filename, Py_file_input) : NULL;
  PyObject *res = compiled ? PyEval_EvalCode(compiled, globals, globals) : NULL;
  int result = res ? 0 : -1;
  if (!res)
    PyErr_Print();
  Py_XDECREF(res);
  Py_XDECREF(compiled);
  return result;
}
%}

%inline %{
Sub *make_sub(int v) { return new Sub(v); }
bool static_builtin_types() {
#if defined(SWIGPYTHON_BUILTIN) && !defined(SWIG_HEAPTYPES)
  return true;
#else
  return false;
#endif
}
bool limited_api() {
#if defined(Py_LIMITED_API)
  return true;
#else
  return false;
#endif
}
bool interpreter_ids() {
#if defined(SWIGPY_INTERPRETER_IDS)
  return true;
#else
  return false;
#endif
}

/* Run code in a new legacy sub-interpreter and end it, as an application embedding Python does. Also runs main_code, if given, in this interpreter before the sub-interpreter ends. Returns 0, or -1 after printing the exception the code raised. */
int run_in_subinterpreter(const char *code, const char *main_code = 0) {
  PyThreadState *main_state = PyThreadState_Swap(NULL);
  PyThreadState *sub_state = Py_NewInterpreter();
  int result = -1;
  if (!sub_state) {
    PyThreadState_Swap(main_state);
    return -1;
  }
  result = run_code(code, "<subinterpreter>");
  if (result == 0 && main_code) {
    PyThreadState_Swap(main_state);
    result = run_code(main_code, "<main interpreter>");
    PyThreadState_Swap(sub_state);
  }
  Py_EndInterpreter(sub_state);
  PyThreadState_Swap(main_state);
  return result;
}
%}
