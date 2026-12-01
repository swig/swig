%module python_subinterpreter

%newobject make_sub;
%nothread run_in_subinterpreter;

%{
static int counted_live = 0;
%}

%inline %{
struct Sub {
  int v;
  Sub(int v) : v(v) {}
};
Sub *make_sub(int v) { return new Sub(v); }
int global_var = 1;
bool module_visible() { return SWIG_GetModule(0) != 0; }
bool type_query(const char *name) { return SWIG_TypeQuery(name) != 0; }
bool interpreter_ids() {
#if defined(SWIGPY_INTERPRETER_IDS)
  return true;
#else
  return false;
#endif
}
bool static_builtin_types() {
#if defined(SWIGPYTHON_BUILTIN) && !defined(SWIG_HEAPTYPES)
  return true;
#else
  return false;
#endif
}
bool is_python_builtin() {
#if defined(SWIGPYTHON_BUILTIN)
  return true;
#else
  return false;
#endif
}

struct Counted {
  Counted() { ++counted_live; }
  ~Counted() { --counted_live; }
};
int live_counted() { return counted_live; }

/* Run code in a new legacy sub-interpreter and end it, as an application embedding Python does. Returns 0, or -1 after printing the exception the code raised. */
int run_in_subinterpreter(const char *code) {
  PyThreadState *main_state = PyThreadState_Swap(NULL);
  PyThreadState *sub_state = Py_NewInterpreter();
  int result = -1;
  if (!sub_state) {
    PyThreadState_Swap(main_state);
    return -1;
  }
  {
    PyObject *main_module = PyImport_AddModule("__main__");
    PyObject *globals = main_module ? PyModule_GetDict(main_module) : NULL;
    PyObject *compiled = globals ? Py_CompileString(code, "<subinterpreter>", Py_file_input) : NULL;
    PyObject *res = compiled ? PyEval_EvalCode(compiled, globals, globals) : NULL;
    if (res)
      result = 0;
    else
      PyErr_Print();
    Py_XDECREF(res);
    Py_XDECREF(compiled);
  }
  Py_EndInterpreter(sub_state);
  PyThreadState_Swap(main_state);
  return result;
}
%}
