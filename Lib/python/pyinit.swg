/* ------------------------------------------------------------
 * The start of the Python initialization function 
 * ------------------------------------------------------------ */

%insert(init) "swiginit.swg"

#if defined SWIGPYTHON_FASTPROXY && !defined SWIGPYTHON_BUILTIN

%insert(runtime) %{
#ifdef __cplusplus
extern "C" {
#endif

/* Method creation and docstring support functions */

SWIGINTERN PyMethodDef *SWIG_PythonGetProxyDoc(const char *name);
SWIGINTERN PyObject *SWIG_PyInstanceMethod_New(PyObject *SWIGUNUSEDPARM(self), PyObject *func);
SWIGINTERN PyObject *SWIG_PyStaticMethod_New(PyObject *SWIGUNUSEDPARM(self), PyObject *func);

#ifdef __cplusplus
}
#endif
%}

#endif

%init %{

#ifdef __cplusplus
extern "C" {
#endif

/* -----------------------------------------------------------------------------
 * constants/methods manipulation
 * ----------------------------------------------------------------------------- */

/* Install Constants */
SWIGINTERN int
SWIG_Python_InstallConstants(PyObject *d, swig_const_info constants[]) {
  PyObject *obj = 0;
  size_t i;
  for (i = 0; constants[i].type; ++i) {
    int res;
    switch(constants[i].type) {
    case SWIG_PY_POINTER:
      obj = SWIG_InternalNewPointerObj(constants[i].pvalue, *(constants[i]).ptype,0);
      break;
    case SWIG_PY_BINARY:
      obj = SWIG_NewPackedObj(constants[i].pvalue, (size_t)constants[i].lvalue, *(constants[i].ptype));
      break;
    default:
      continue;
    }
    if (!obj)
      return -1;
    res = PyDict_SetItemString(d, constants[i].name, obj);
    SWIG_Py_DECREF(obj);
    if (res != 0)
      return -1;
  }
  return 0;
}

/* -----------------------------------------------------------------------------
 * Patch %callback methods' docstrings to hold the callback ptrs
 * -----------------------------------------------------------------------------*/

SWIGINTERN void
SWIG_Python_FixMethods(PyMethodDef *methods, const swig_const_info *const_table, swig_type_info **types, swig_type_info **types_initial) {
  size_t i;
  for (i = 0; methods[i].ml_name; ++i) {
    const char *c = methods[i].ml_doc;
    if (!c) continue;
    c = strstr(c, "swig_ptr: ");
    if (c) {
      int j;
      const swig_const_info *ci = 0;
      const char *name = c + 10;
      for (j = 0; const_table[j].type; ++j) {
	if (strncmp(const_table[j].name, name, 
		    strlen(const_table[j].name)) == 0) {
	  ci = &(const_table[j]);
	  break;
	}
      }
      if (ci) {
	void *ptr = (ci->type == SWIG_PY_POINTER) ? ci->pvalue : 0;
	if (ptr) {
	  size_t shift = (size_t)((ci->ptype) - types);
	  swig_type_info *ty = types_initial[shift];
	  size_t ldoc = (size_t)(c - methods[i].ml_doc);
	  size_t lptr = strlen(ty->name)+2*sizeof(void*)+2;
	  char *ndoc = (char*)malloc(ldoc + lptr + 10);
	  if (ndoc) {
	    char *buff = ndoc;
	    memcpy(buff, methods[i].ml_doc, ldoc);
	    buff += ldoc;
	    memcpy(buff, "swig_ptr: ", 10);
	    buff += 10;
	    SWIG_PackVoidPtr(buff, ptr, ty->name, lptr);
	    methods[i].ml_doc = ndoc;
	  }
	}
      }
    }
  }
} 

#ifdef __cplusplus
}
#endif

%}

#if defined SWIGPYTHON_FASTPROXY && !defined SWIGPYTHON_BUILTIN

%init %{

#ifdef __cplusplus
extern "C" {
#endif

/* -----------------------------------------------------------------------------
 * Method creation and docstring support functions
 * ----------------------------------------------------------------------------- */

/* -----------------------------------------------------------------------------
 * Function to find the method definition with the correct docstring for the
 * proxy module as opposed to the low-level API
 * ----------------------------------------------------------------------------- */

SWIGINTERN PyMethodDef *SWIG_PythonGetProxyDoc(const char *name) {
  /* Find the function in the modified method table */
  size_t offset = 0;
  int found = 0;
  while (SwigMethods_proxydocs[offset].ml_meth != NULL) {
    if (strcmp(SwigMethods_proxydocs[offset].ml_name, name) == 0) {
      found = 1;
      break;
    }
    offset++;
  }
  /* Use the copy with the modified docstring if available */
  return found ? &SwigMethods_proxydocs[offset] : NULL;
}

/* -----------------------------------------------------------------------------
 * Wrapper of PyInstanceMethod_New() used in Python 3
 * It is exported to the generated module, used for -fastproxy
 * ----------------------------------------------------------------------------- */

SWIGINTERN PyObject *SWIG_PyInstanceMethod_New(PyObject *SWIGUNUSEDPARM(self), PyObject *func) {
  if (PyCFunction_Check(func)) {
    PyCFunctionObject *funcobj = (PyCFunctionObject *)func;
    PyMethodDef *ml = SWIG_PythonGetProxyDoc(funcobj->m_ml->ml_name);
    if (ml)
      func = PyCFunction_NewEx(ml, funcobj->m_self, funcobj->m_module);
  }
  return PyInstanceMethod_New(func);
}

/* -----------------------------------------------------------------------------
 * Wrapper of PyStaticMethod_New()
 * It is exported to the generated module, used for -fastproxy
 * ----------------------------------------------------------------------------- */

SWIGINTERN PyObject *SWIG_PyStaticMethod_New(PyObject *SWIGUNUSEDPARM(self), PyObject *func) {
  if (PyCFunction_Check(func)) {
    PyCFunctionObject *funcobj = (PyCFunctionObject *)func;
    PyMethodDef *ml = SWIG_PythonGetProxyDoc(funcobj->m_ml->ml_name);
    if (ml)
      func = PyCFunction_NewEx(ml, funcobj->m_self, funcobj->m_module);
  }
  return PyStaticMethod_New(func);
}

#ifdef __cplusplus
}
#endif

%}

#endif

%init %{

/* -----------------------------------------------------------------------------*
 *  Partial Init method
 * -----------------------------------------------------------------------------*/

SWIGINTERN int SWIG_mod_exec(PyObject *module);

#ifdef SWIGPYTHON_ABI3T

/* Under abi3t, PyObject is opaque (_Py_OPAQUE_PYOBJECT), so PyModuleDef_Base and
 * PyModuleDef (which embed PyObject_HEAD) are not declared, and neither is
 * PyModuleDef_Init()/PyInit_<name>(). The replacement, new in Python 3.15 (PEP 803),
 * is a PyModExport_<name>() entry point that returns a PySlot[] array directly;
 * the loader builds the module object itself via PyModule_FromSlotsAndSpec()/
 * PyModule_Exec(), so this function only has to describe the module, not build it.
 *
 * PyABIInfo_VAR() declares a plain static (internal-linkage) variable, so it must
 * not be placed under the extern "C" below (which applies to a single declaration
 * only, and a static variable cannot have "C" linkage). */
PyABIInfo_VAR(SWIG_module_abiinfo);

#ifdef __cplusplus
extern "C"
#endif
SWIGEXPORT
PySlot *
SWIG_init_export(void) {

  /* The PySlot_PTR macros are used as, unlike PySlot_FUNC and PySlot_DATA, they do not need C++20 designated initializers. */
  static struct PySlot SwigSlots[] = {
    PySlot_PTR(Py_mod_exec, SWIG_mod_exec),
    PySlot_PTR(Py_mod_abi, &SWIG_module_abiinfo),
#ifdef SWIGPYTHON_NOGIL
    PySlot_PTR(Py_mod_gil, Py_MOD_GIL_NOT_USED),
#endif
    /* Unlike PyModuleDef.m_methods, PyModExport's slots do not implicitly add
     * the methods to the module; Py_mod_methods must be supplied explicitly. */
    PySlot_PTR_STATIC(Py_mod_methods, SwigMethods),
    /* Not PySlot_END, which is only {0} in early 3.15 headers and so gives -Wmissing-field-initializers */
    {0, 0, {0}, {0}}
  };

  return SwigSlots;
}

#else

#ifdef __cplusplus
extern "C"
#endif
SWIGEXPORT
PyObject*
SWIG_init(void) {

  static PyModuleDef_Slot SwigSlots[] = {
    { Py_mod_exec, (void *)SWIG_mod_exec },
#ifdef SWIGPYTHON_NOGIL
#ifdef Py_GIL_DISABLED
    { Py_mod_gil, Py_MOD_GIL_NOT_USED },
#endif
#endif
    { 0, NULL }
  };

  static struct PyModuleDef SWIG_module = {
    PyModuleDef_HEAD_INIT,
    SWIG_name,
    NULL,
    0,
    SwigMethods,
    SwigSlots,
    NULL,
    NULL,
    NULL
  };

  return PyModuleDef_Init(&SWIG_module);
}

#endif

SWIGINTERN int SWIG_mod_exec(PyObject *m) {
  PyObject *d, *md, *globals;
  SwigPyInterpreterData *interp;

#if defined(SWIGPYTHON_BUILTIN)
  PyTypeObject *builtin_pytype;
  int builtin_base_count;
  swig_type_info *builtin_basetype;
  PyObject *tuple;
  SwigPyStaticVar *static_getset;
  PyTypeObject *metatype;
  PyObject *public_interface, *public_symbol;
  PyObject *self = 0;
  int i;

  (void)builtin_pytype;
  (void)builtin_base_count;
  (void)builtin_basetype;
  (void)tuple;
  (void)static_getset;
  (void)self;
#endif

  (void)globals;

  /* Create singletons now to avoid potential deadlocks with multi-threaded usage after module initialization */
  interp = SWIG_Python_NewInterpreterData();
  if (!interp)
    return -1;
#if defined(SWIGPYTHON_BUILTIN)
  /* Metaclass is used to implement static member variables */
  metatype = SwigPyObjectType_Type();
  if (!metatype || !SwigPyStaticVar_Type())
    return -1;
#endif
  if (!SWIG_This() || !SWIG_Python_TypeCache() || !SwigPyPacked_Type() || !SwigVarLink_Type() || !SwigPyObject_Type())
    return -1;
#if defined(SWIGPYTHON_BUILTIN) && defined(Py_LIMITED_API)
  SWIG_Python_AddObjectDealloc(interp->object_type);
#endif

  /* Fix SwigMethods to carry the callback ptrs when needed */
  SWIG_Python_FixMethods(SwigMethods, swig_const_table, swig_types, swig_type_initial);

#if defined(SWIGPYTHON_NOGIL) && !defined(SWIGPYTHON_ABI3T)
#ifdef Py_GIL_DISABLED
  /* With the free-threaded stable ABI the Py_mod_gil declaration is made statically via the
   * Py_mod_gil slot in SWIG_init_export() instead, since PyUnstable_Module_SetGIL()
   * is unavailable under Py_LIMITED_API. */
  PyUnstable_Module_SetGIL(m, Py_MOD_GIL_NOT_USED);
#endif
#endif

  md = d = PyModule_GetDict(m);
  (void)md;

  SWIG_Python_SetModuleClientData(&swig_module);
  SWIG_InitializeModule(0);
  /* SWIG_Python_SetModule() cannot return a failure, so it leaves the exception set */
  if (PyErr_Occurred() || SWIG_Python_UseModule(interp, &swig_module) < 0)
    return -1;

#ifdef SWIGPYTHON_BUILTIN
  public_interface = PyList_New(0);
  if (!public_interface)
    return -1;
  public_symbol = 0;
  (void)public_symbol;

  if (PyDict_SetItemString(md, "__all__", public_interface) != 0) {
    SWIG_Py_DECREF(public_interface);
    return -1;
  }
  SWIG_Py_DECREF(public_interface);
  for (i = 0; SwigMethods[i].ml_name != NULL; ++i) {
    if (SwigPyBuiltin_AddPublicSymbol(public_interface, SwigMethods[i].ml_name) != 0)
      return -1;
  }
  for (i = 0; swig_const_table[i].name != 0; ++i) {
    if (SwigPyBuiltin_AddPublicSymbol(public_interface, swig_const_table[i].name) != 0)
      return -1;
  }
#endif

  if (SWIG_InstallConstants(d,swig_const_table) != 0)
    return -1;
%}

