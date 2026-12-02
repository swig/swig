%module python_implicitconv_threads

// An implicit conversion running in one thread must not make the explicit constructor fail in another thread
%implicitconv Num;

// The constructor calls the hook, which needs the GIL
%nothreadallow Num::Num;

%{
// Python function called by the Num(int) constructor, which lets the runme hold a thread inside an implicit conversion
static PyObject *constructor_hook = 0;
%}

%inline %{
void set_constructor_hook(PyObject *hook) {
  PyObject *old = constructor_hook;
  constructor_hook = 0;
  if (hook != Py_None) {
    Py_INCREF(hook);
    constructor_hook = hook;
  }
  Py_XDECREF(old);
}

struct Num {
  int v;
  Num(int v) : v(v) {
    // Called from C++ rather than from %pythonprepend code, which -builtin drops as it has no proxy class
    if (constructor_hook) {
      PyObject *res = PyObject_CallFunction(constructor_hook, "i", v);
      Py_XDECREF(res);
    }
  }
  // Fails with a TypeError while the current thread converts an argument to Num implicitly
  explicit Num(const char *) : v(-1) {}
};

// An int argument is converted to Num implicitly by calling Num(int)
int num_value(const Num &n) { return n.v; }
%}
