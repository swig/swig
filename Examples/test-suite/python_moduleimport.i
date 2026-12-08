#if !defined(SWIGPYTHON_BUILTIN)
%define MODULEIMPORT
"
# print 'Loading low-level module $module'
import $module
# print 'Module has loaded'
extra_import_variable = 'custom import of $module'
"
%enddef

#else
%define MODULEIMPORT
"
# print 'Loading low-level module $module'
extra_import_variable = 'custom import of $module'
from $module import *
# print 'Module has loaded'
"
%enddef
#endif

%module(moduleimport=MODULEIMPORT) python_moduleimport

%inline %{
int simple_function(int i) { return i; }
int globalvar = 99;
const char * runtime_version() { return SWIG_RUNTIME_VERSION; }
%}

// A constant whose value cannot be made fails the import with that error, while the runme sets sys.python_moduleimport_fail
%{
static PyObject *checked_constant_value(void) {
  if (PySys_GetObject("python_moduleimport_fail")) {
    PyErr_SetString(PyExc_ValueError, "constant value failed");
    return NULL;
  }
  return PyLong_FromLong(1);
}
%}

%typemap(constcode, noblock=1) int CHECKED_CONSTANT {
  %set_constant("$symname", checked_constant_value());
}

%constant int CHECKED_CONSTANT = 1;
