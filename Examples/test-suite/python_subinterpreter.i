%module python_subinterpreter

%newobject make_sub;
%nothread run_in_subinterpreter;
%nothread reinitialize_and_exit;
%nothread module_visible;
%nothread type_query;
%nothread remember_this_and_type_cache;
%nothread own_this_and_type_cache;
%nothread leak_reference;
%ignore Hidden;

%{
#include <string>
static int counted_live = 0;
static PyObject *remembered_this_string = NULL;
static PyObject *remembered_type_cache = NULL;

/* Run code in the __main__ module. Returns 0, or -1 after printing the exception the code raised. */
static int run_code(const char *code) {
  PyObject *main_module = PyImport_AddModule("__main__");
  PyObject *globals = main_module ? PyModule_GetDict(main_module) : NULL;
  PyObject *compiled = globals ? Py_CompileString(code, "<string>", Py_file_input) : NULL;
  PyObject *res = compiled ? PyEval_EvalCode(compiled, globals, globals) : NULL;
  int result = res ? 0 : -1;
  if (!res)
    PyErr_Print();
  Py_XDECREF(res);
  Py_XDECREF(compiled);
  return result;
}

static std::string reinitialize_code;

/* Twice initialize Python again, run reinitialize_code and end Python, as an application embedding Python can do. Exits the process with 1 if the code raised an exception. */
static void reinitialize_at_exit() {
  int i;
  for (i = 0; i < 2; ++i) {
    Py_Initialize();
    int result = run_code(reinitialize_code.c_str());
    Py_Finalize();
    if (result != 0)
      _Exit(1);
  }
}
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
void remember_this_and_type_cache() { remembered_this_string = SWIG_This(); remembered_type_cache = SWIG_Python_TypeCache(); }
bool own_this_and_type_cache() { return SWIG_This() != remembered_this_string && SWIG_Python_TypeCache() != remembered_type_cache; }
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
bool heap_types() {
#if defined(SWIG_HEAPTYPES)
  return true;
#else
  return false;
#endif
}
/* Add a reference that is never released */
void leak_reference(PyObject *obj) { Py_IncRef(obj); }

/* The private inheritance makes PrivatelyDerived and Hidden equivalent types of Base in the type table, which get the class data of Base */
struct Base {};
struct Derived : Base {};
struct PrivatelyDerived : private Derived {};
struct Hidden : private Derived {};
Base *get_base() { static Base base; return &base; }
Hidden *get_hidden() { static Hidden hidden; return &hidden; }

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
  result = run_code(code);
  Py_EndInterpreter(sub_state);
  PyThreadState_Swap(main_state);
  return result;
}

/* End Python with Py_Exit(), as Py_Finalize() called by the main program aborts in a debug build of Python 3.13 or later, and exit the process with 0 if reinitialize_at_exit() runs the code without an exception. Only for a separate process. */
void reinitialize_and_exit(const char *code) {
  reinitialize_code = code;
  atexit(reinitialize_at_exit);
  Py_Exit(0);
}
%}
