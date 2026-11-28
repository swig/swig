%module python_subinterpreter

%inline %{
struct Sub {
  int v;
  Sub(int v) : v(v) {}
};
bool module_visible() { return SWIG_GetModule(0) != 0; }
bool type_query(const char *name) { return SWIG_TypeQuery(name) != 0; }
bool static_builtin_types() {
#if defined(SWIGPYTHON_BUILTIN) && !defined(SWIG_HEAPTYPES)
  return true;
#else
  return false;
#endif
}
%}
