/* -----------------------------------------------------------------------------
 * pyrun.swg
 *
 * This file contains the runtime support for Python modules and includes code for managing global variables and pointer
 * type checking. The overview below describes how the runtime data, the classes and the wrapped objects are made, shared
 * and freed.
 *
 * Terms
 * -----
 *
 * Python runtime: set up by Py_Initialize() and torn down by Py_FinalizeEx(). A process can run one after another. Python
 *   never unloads the shared library of a module, so its C/C++ static variables are kept from one to the next.
 * Interpreter: the main interpreter or a sub-interpreter (Doc/Manual/Python.html#Python_subinterpreters). Each one imports
 *   a module into its own sys.modules and must only use the Python objects it created. The C/C++ data is shared.
 * Module: an extension module, such as _example.so. The SWIG runtime is compiled into each module as static functions and
 *   variables (SWIGRUNTIME), so each module has its own copy of the static variables of this file. Python calls the exec
 *   function, SWIG_mod_exec(), once in each interpreter importing the module.
 * Runtime type data: the swig_type_info, swig_cast_info and swig_module_info of swigrun.swg. They are static variables of
 *   the modules, so every interpreter shares them and they are kept from one Python runtime to the next.
 * Runtime data module: SWIG_RUNTIME_MODULE, "swig_runtime_data" followed by SWIG_RUNTIME_VERSION, which the first SWIG
 *   module imported into an interpreter adds to its sys.modules (Doc/Manual/Python.html#Python_runtime_module).
 *
 * C/C++ data shared by the interpreters
 * -------------------------------------
 *
 *   swig_module_info A --next--> swig_module_info B --next--> ... --next--> A               the list of modules
 *     types[i] --> swig_type_info "Foo *"
 *                    clientdata --> SwigPyClientData --next--> SwigPyClientData --next--> 0   the class data list
 *                                     interp: record of          interp: record of
 *                                     the main interpreter       a sub-interpreter
 *
 * SWIG_InitializeModule() in swiginit.swg adds a module to the list the first time it is imported into the process. A type
 * already in a module in the list is used instead of the module's own swig_type_info for it, so a pointer can pass from one
 * module to another. Modules built with -builtin, with another SWIG_RUNTIME_VERSION or with another SWIG_TYPE_TABLE have a
 * list of their own. Modules compiled with SWIG_LINK_RUNTIME all use the list that SWIG_ReturnGlobalTypeList() returns, from
 * the application, and runtime data of their own. The module_clientdata of each swig_module_info is a
 * SwigPyModuleClientData, the functions with which one module makes every module in the list clear or forget its runtime
 * data at the end (see "Life cycle" below).
 *
 * The clientdata of a swig_type_info starts a list with the class data of each interpreter having a class for the type
 * (SWIG_Python_ClientData()). SWIG_TypeClientData() gives the list to the equivalent types too, such as a typedef of the
 * class. owndata marks the type it was made for. A SwigPyClientData gives:
 *   - klass: the proxy class, or the -builtin type of a class with implicit conversions;
 *   - pytype: the -builtin type;
 *   - destroy: the destructor wrapper, from the __swig_destroy__ attribute of a proxy class;
 *   - newraw and newargs: the __new__ method of a proxy class and its arguments, to make a proxy object without __init__.
 * The class data holds references on these objects until the interpreter ends, on a -builtin type only when it is a heap type.
 * The first entry for a -builtin type is a static variable of the module defining it.
 *
 * Python objects of an interpreter
 * --------------------------------
 *
 * An arrow is a reference, except from a capsule to the pointer it wraps:
 *
 *   runtime data module --+--> runtime types: SwigPyObject, SwigPyPacked, SwigVarLink,
 *                         |      SwigPyObjectType and SwigPyStaticVar with -builtin
 *                         +--> module capsule ----------------------------------------> the list of modules
 *                         +--> classes_capsule --> capsule --> record (SwigPyInterpreterData):
 *                                                    ^           - the runtime types
 *   each owning SwigPyObject ------------------------+           - the "this" string (SWIG_This())
 *                                                                - the type query cache (SWIG_Python_TypeQuery())
 *                                                                - the "__swig_container" string (pycontainer.swg)
 *                                                                - the module capsule
 *                                                                - a module in the list, to reach every type
 *
 * The module capsule (SWIGPY_CAPSULE_NAME) wraps the list of modules. SWIG_Python_GetModule() looks for it in the runtime
 * data module, then in the state dict of the main interpreter (SWIGPY_PROCESS_CAPSULE, from Python 3.8 and not with the
 * limited API). A module finding none calls SWIG_Python_SetModule(), which adds the module capsule the module already uses
 * in another interpreter (its static Swig_Capsule_global, a borrowed pointer) or creates a new one. So the first module
 * imported in a Python runtime creates it. Without the state dict of the main interpreter, the first module imported into a
 * sub-interpreter can create another module capsule.
 *
 * The exec function of the first module imported into an interpreter creates its record and the runtime types
 * (SWIG_Python_NewInterpreterData()). The modules find the record through the runtime data module and the interpreter id
 * (SWIG_Python_InterpreterData()), caching it in Swig_InterpreterData_global. Without interpreter ids, before Python 3.7 or
 * with the limited API before Python 3.9, every interpreter shares one record, so sub-interpreters are not supported. A
 * function needing the record in an interpreter with no SWIG module imported, such as one called through the header made
 * by -external-runtime, raises a RuntimeError (SWIG_Python_NoInterpreterData()).
 *
 * Two capsules (SWIGPY_INTERPRETER_CAPSULE_NAME) wrap the record. An owning SwigPyObject holds capsule, as its destructor
 * needs the class data of its interpreter. A proxy class can hold an owning wrapper, such as in a class attribute, so the
 * class data would keep capsule for ever if it released the class with capsule. classes_capsule, held only by the runtime
 * data module, releases the classes instead when the interpreter ends.
 *
 * Life cycle
 * ----------
 *
 *   exec function of a module
 *     SWIG_Python_NewInterpreterData()    find or create the record of the interpreter and its runtime types
 *     SWIG_Python_GetModule()             find the module capsule
 *     SWIG_InitializeModule()             join its list or start one, SWIG_Python_SetModule()
 *     -builtin types                      create them, add their class data (SWIG_Python_SetBuiltinClientData())
 *   class statement in the Python module
 *     swigregister function               add the class data (SWIG_Python_TypeNewClientData())
 *   end of the interpreter, Py_EndInterpreter() or Py_FinalizeEx()
 *     runtime data module cleared         classes_capsule destroyed: SWIG_Python_ReleaseInterpreterClasses() releases the
 *                                           classes, then capsule
 *     last owning wrapper freed           capsule destroyed: SWIG_Python_DestroyInterpreterData() resets the class data of
 *                                           the interpreter and the record, releasing the Python objects of the record
 *     last holder released                module capsule destroyed: SWIG_Python_DestroyModule() calls the
 *                                           SWIG_Python_ClearModule() of every module, freeing its class data and records
 *   end of Py_FinalizeEx()                SWIG_Python_ForgetModules(), registered with Py_AtExit() by the module that
 *                                           created the module capsule, makes every module forget the Python objects
 *                                           still kept, without releasing them
 *
 * Destroying capsule resets the record, with its id set to -1, rather than freeing it, as a module can still point to it in
 * Swig_InterpreterData_global. The module that allocated it reuses it for another interpreter
 * (Swig_InterpreterData_allocated). The class data of the interpreter is reset too, for the next interpreter using the
 * class. Its destroy method is only released then, as an owning wrapper can be freed after its interpreter has ended, such
 * as one held by C/C++ code.
 *
 * The state dict of the main interpreter keeps the module capsule until Py_FinalizeEx(). When there are two module capsules,
 * destroying one of them leaves the class data of the types still used through the other. A wrapper leaked past
 * Py_FinalizeEx() keeps the module capsule and its record for ever, which is why SWIG_Python_ForgetModules() is needed.
 * When Py_Initialize() runs again, the list of modules and the runtime type data are kept and the first module imported
 * creates a new module capsule.
 *
 * Wrapped objects and classes
 * ---------------------------
 *
 * A SwigPyObject wraps a C/C++ pointer (ptr) of a type (ty). It owns the pointer when own is SWIG_POINTER_OWN.
 * SwigPyObject_SetOwn() makes every change of ownership: thisown, disown(), acquire(), own() and converting an argument
 * with SWIG_POINTER_DISOWN. An owning SwigPyObject holds the capsule of the record of its interpreter, which moves with the
 * ownership. SwigPyObject_dealloc() calls the destroy method from the class data of that interpreter, then releases the
 * capsule last. An owning SwigPyObject with no destroy method reports a memory leak with PyErr_WriteUnraisable() unless
 * SWIG_PYTHON_SILENT_MEMLEAK is defined. The next member chains further SwigPyObjects added to the same object, such as by
 * __init__ running again. swigdict is the __dict__ of a -builtin object. weakreflist holds the weak references to the object.
 *
 *                      proxy classes                                 -builtin
 *                      -------------                                 --------
 *   class              a Python class made by the class statement    a heap type made by the exec function with
 *                      of the Python module                          PyType_FromSpecWithBases(), its metaclass being
 *                                                                    the SwigPyObjectType of the interpreter
 *   held by            the Python module, its instances and the      the module object, its instances and subclasses,
 *                      class data until the interpreter ends         the class data until the interpreter ends
 *   object             a proxy object, whose "this" attribute holds  the object is its own SwigPyObject
 *                      a SwigPyObject
 *   constructor        __init__ calls the constructor wrapper, such  the tp_init slot is the constructor wrapper
 *                      as new_Foo, returning an owning SwigPyObject  (SWIG_BUILTIN_INIT)
 *   returned pointer   a SwigPyObject in a proxy object made with    an object of the type in the class data (pytype)
 *                      newraw, without calling __init__
 *   destructor         SwigPyObject_dealloc() calls destroy          tp_dealloc calls the destructor wrapper directly
 *                                                                    (SwigPyBuiltin_destructor_closure())
 *   holds capsule      an owning SwigPyObject                        never, as it needs no class data
 *
 * A pointer of a type with no class in the interpreter is returned as a SwigPyObject, which holds capsule when owning the
 * pointer, as SwigPyObject_dealloc() frees it, with -builtin too. A -builtin type holds a reference on its metaclass
 * (SwigPyBuiltin_SetMetaType()), which the tp_traverse and tp_dealloc slots of SwigPyObjectType visit and release. The
 * capsules of the -builtin modules have other names, so they share no types or records with the other modules. When
 * SWIG_NO_HEAPTYPES is defined, the runtime types and the -builtin types are static types shared by every interpreter.
 * Sub-interpreters cannot then be used with -builtin and Py_Initialize() cannot be called again after Py_FinalizeEx().
 *
 * A SwigPyPacked holds a copy of a value, such as a C++ member pointer. For a smart pointer, such as std::shared_ptr, the
 * wrapped pointer points to a smart pointer made for the wrapper, which the destructor wrapper deletes. A director object
 * holds its Python object (swig_self) without a reference while Python owns the C++ object, then with one once C++ owns
 * it, such as after __disown__().
 *
 * Global variables (cvar) and constants
 * -------------------------------------
 *
 * The exec function adds a SwigVarLink object, cvar, to each module object. It holds the getter and setter functions of
 * each global variable (SWIG_addvarlink()), which convert the value on every access. The getter of a class type returns a
 * wrapper not owning the variable. Static member variables use the same functions, as properties of a proxy class or as
 * SwigPyStaticVar descriptors of a -builtin type, which SwigPyObjectType also sets. A read only global variable of a
 * -builtin module is also added to the module object, as its value when imported. Constants are added to the module
 * object, a pointer as a SwigPyObject not owning it (SWIG_Python_InstallConstants()).
 *
 * Modules built by other SWIG releases
 * ------------------------------------
 *
 * Modules built by SWIG releases with the same SWIG_RUNTIME_VERSION share the runtime data module, the list of modules, the
 * records and the class data. SwigPyInterpreterData and SwigPyModuleClientData have a version member, so a later release
 * can add members after the existing ones. A change to SwigPyObject or SwigPyClientData needs a new SWIG_RUNTIME_VERSION.
 *
 * Threads
 * -------
 *
 * The runtime data is changed without a lock when a module is imported, when class data is added and when an interpreter
 * ends. This relies on the GIL or, with a free threading build of Python, on these not running at the same time in
 * different threads. So modules built with -nogil must be imported from one thread before starting the threads using them.
 * Interpreters using them must not run at the same time (Doc/Manual/Python.html#Python_free_threading).
 * ----------------------------------------------------------------------------- */

#if PY_VERSION_HEX < 0x03050000
# error "This version of SWIG only supports Python >= 3.5"
#endif

/* Common SWIG API */

/* for raw pointers */
#define SWIG_Python_ConvertPtr(obj, pptr, type, flags)  SWIG_Python_ConvertPtrAndOwn(obj, pptr, type, flags, 0)
#define SWIG_ConvertPtr(obj, pptr, type, flags)         SWIG_Python_ConvertPtr(obj, pptr, type, flags)
#define SWIG_ConvertPtrAndOwn(obj,pptr,type,flags,own)  SWIG_Python_ConvertPtrAndOwn(obj, pptr, type, flags, own)

#ifdef SWIGPYTHON_BUILTIN
#define SWIG_NewPointerObj(ptr, type, flags)            SWIG_Python_NewPointerObj(self, ptr, type, flags)
#else
#define SWIG_NewPointerObj(ptr, type, flags)            SWIG_Python_NewPointerObj(NULL, ptr, type, flags)
#endif

#define SWIG_InternalNewPointerObj(ptr, type, flags)	SWIG_Python_NewPointerObj(NULL, ptr, type, flags)

#define SWIG_CheckImplicit(ty)                          SWIG_Python_CheckImplicit(ty) 
#define SWIG_AcquirePtr(ptr, src)                       SWIG_Python_AcquirePtr(ptr, src)
#define swig_owntype                                    int

/* for raw packed data */
#define SWIG_ConvertPacked(obj, ptr, sz, ty)            SWIG_Python_ConvertPacked(obj, ptr, sz, ty)
#define SWIG_NewPackedObj(ptr, sz, type)                SWIG_Python_NewPackedObj(ptr, sz, type)

/* for class or struct pointers */
#define SWIG_ConvertInstance(obj, pptr, type, flags)    SWIG_ConvertPtr(obj, pptr, type, flags)
#define SWIG_NewInstanceObj(ptr, type, flags)           SWIG_NewPointerObj(ptr, type, flags)

/* for C or C++ function pointers */
#define SWIG_ConvertFunctionPtr(obj, pptr, type)        SWIG_Python_ConvertFunctionPtr(obj, pptr, type)
#define SWIG_NewFunctionPtrObj(ptr, type)               SWIG_Python_NewPointerObj(NULL, ptr, type, 0)

/* for C++ member pointers, ie, member methods */
#define SWIG_ConvertMember(obj, ptr, sz, ty)            SWIG_Python_ConvertPacked(obj, ptr, sz, ty)
#define SWIG_NewMemberObj(ptr, sz, type)                SWIG_Python_NewPackedObj(ptr, sz, type)


/* Runtime API */

#define SWIG_GetModule(clientdata)                      SWIG_Python_GetModule(clientdata)
#define SWIG_SetModule(clientdata, pointer)             SWIG_Python_SetModule(pointer)
#define SWIG_NewClientData(obj)                         SwigPyClientData_New(obj)

#define SWIG_SetErrorObj                                SWIG_Python_SetErrorObj                            
#define SWIG_SetErrorMsg                        	SWIG_Python_SetErrorMsg				   
#define SWIG_ErrorType(code)                    	SWIG_Python_ErrorType(code)                        
#define SWIG_Error(code, msg)            		SWIG_Python_SetErrorMsg(SWIG_ErrorType(code), msg) 
#define SWIG_fail                        		goto fail					   

/* Runtime API implementation */

/* Error manipulation */

SWIGINTERN void 
SWIG_Python_SetErrorObj(PyObject *errtype, PyObject *obj) {
  SWIG_PYTHON_THREAD_BEGIN_BLOCK; 
  PyErr_SetObject(errtype, obj);
  SWIG_Py_DECREF(obj);
  SWIG_PYTHON_THREAD_END_BLOCK;
}

SWIGINTERN void 
SWIG_Python_SetErrorMsg(PyObject *errtype, const char *msg) {
  SWIG_PYTHON_THREAD_BEGIN_BLOCK;
  PyErr_SetString(errtype, msg);
  SWIG_PYTHON_THREAD_END_BLOCK;
}

#define SWIG_Python_Raise(obj, type, desc)  SWIG_Python_SetErrorObj(SWIG_Python_ExceptionType(desc), obj)

/* Set a constant value. The dict d takes the reference to obj, which is NULL with an exception set if making it failed. An
   exception is left set on failure, which fails the import of the module. */

#if defined(SWIGPYTHON_BUILTIN)

SWIGINTERN int
SwigPyBuiltin_AddPublicSymbol(PyObject *seq, const char *key) {
  PyObject *s = PyUnicode_InternFromString(key);
  int res = s ? PyList_Append(seq, s) : -1;
  SWIG_Py_XDECREF(s);
  return res;
}

SWIGINTERN void
SWIG_Python_SetConstant(PyObject *d, PyObject *public_interface, const char *name, PyObject *obj) {   
  if (obj) {
    if (PyDict_SetItemString(d, name, obj) == 0 && public_interface)
      SwigPyBuiltin_AddPublicSymbol(public_interface, name);
    SWIG_Py_DECREF(obj);
  }
}

#else

SWIGINTERN void
SWIG_Python_SetConstant(PyObject *d, const char *name, PyObject *obj) {   
  if (obj) {
    PyDict_SetItemString(d, name, obj);
    SWIG_Py_DECREF(obj);
  }
}

#endif

/* Create/obtain the swig_runtime_data module of the current (sub-)interpreter, which is used across different SWIG generated
   modules, NULL with an exception set on failure. It is not cached, as each (sub-)interpreter has its own module. */
SWIGINTERN PyObject *
SWIG_runtime_data_module(void) {
#if (PY_VERSION_HEX >= 0x030d0000) && (!defined(Py_LIMITED_API) || Py_LIMITED_API+0 >= 0x030d0000)
  return PyImport_AddModuleRef(SWIG_RUNTIME_MODULE);
#else
  PyObject *runtime_data_module = PyImport_AddModule(SWIG_RUNTIME_MODULE);
  SWIG_Py_XINCREF(runtime_data_module);
  return runtime_data_module;
#endif
}

/* PyModule_AddObject() for the swig_runtime_data module */
SWIGINTERN int
SWIG_Python_AddRuntimeObject(const char *name, PyObject *obj) {
  PyObject *runtime_data_module = SWIG_runtime_data_module();
  int res = runtime_data_module ? PyModule_AddObject(runtime_data_module, name, obj) : -1;
  SWIG_Py_XDECREF(runtime_data_module);
  return res;
}

/* PyObject_GetAttrString() for the swig_runtime_data module */
SWIGINTERN PyObject *
SWIG_Python_GetRuntimeObject(const char *name) {
  PyObject *runtime_data_module = SWIG_runtime_data_module();
  PyObject *obj = runtime_data_module ? PyObject_GetAttrString(runtime_data_module, name) : 0;
  SWIG_Py_XDECREF(runtime_data_module);
  return obj;
}

#ifdef SWIG_HEAPTYPES
/* Add the runtime heap type pytype, NULL if creating it failed, to the swig_runtime_data module. Returns the type for the
   runtime data of the (sub-)interpreter, or NULL with an exception set. */
SWIGINTERN PyTypeObject *
SWIG_Python_AddRuntimeType(const char *name, PyObject *pytype) {
  if (pytype && SWIG_Python_AddRuntimeObject(name, pytype) != 0) {
    SWIG_Py_DECREF(pytype);
    return NULL;
  }
  SWIG_Py_XINCREF(pytype);
  return (PyTypeObject *)pytype;
}
#endif

/* -----------------------------------------------------------------------------
 * The runtime data of each (sub-)interpreter
 * ----------------------------------------------------------------------------- */

#ifdef __cplusplus
extern "C" {
#endif

/* The id of the current (sub-)interpreter can be found from Python 3.7, or 3.9 with the limited API, which has no
   PyInterpreterState_Get() before then. Otherwise every interpreter is taken to have id 0, so the interpreters share the
   runtime data and the classes, as in SWIG 4.5 and earlier. */
#if defined(Py_LIMITED_API)
# if Py_LIMITED_API+0 >= 0x03090000
#  define SWIGPY_INTERPRETER_IDS
# endif
#elif PY_VERSION_HEX >= 0x03070000
# define SWIGPY_INTERPRETER_IDS
#endif

SWIGRUNTIMEINLINE int64_t
SWIG_Python_InterpreterId(void) {
#if !defined(SWIGPY_INTERPRETER_IDS)
  return 0;
#elif PY_VERSION_HEX >= 0x03090000
  return PyInterpreterState_GetID(PyInterpreterState_Get());
#else
  return PyInterpreterState_GetID(PyThreadState_Get()->interp);
#endif
}

/* The runtime data of a (sub-)interpreter, shared by the modules using the same capsule wrapping the module information. Python
   objects such as the SwigPyObject type must not be used by more than one interpreter. Two capsules hold the record. The first,
   capsule, is held by each owning wrapper made in the interpreter, as its destructor needs the class data. The record is reset
   for reuse when this capsule is destroyed. The second, classes_capsule, is held by the swig_runtime_data module of the
   interpreter and holds a reference on the first. It releases the classes when the module is cleared at the end of the
   interpreter, as a class holding an owning wrapper, such as in a class attribute, would otherwise keep the first capsule for
   ever. Only the module that made the record resets it. It reuses or frees the record once its id is -1 and its capsule is NULL.
   Modules built by other SWIG releases with the same SWIG_RUNTIME_VERSION use the record too, as the classes of an interpreter
   are found through its one record, which can be older or newer than the module. A later release can only add members after
   these and increase SWIGPY_INTERPRETER_DATA_VERSION. It must check the version of a record before using a member it added and
   keep that data elsewhere for an older record. Any other change, such as a member that older modules would have to keep up to
   date, needs a new SWIG_RUNTIME_VERSION. */
typedef struct SwigPyInterpreterData {
  int version;
  int64_t id;                           /* the id of the interpreter, -1 once the record is reset */
  PyObject *capsule;                    /* the capsule held by the owning wrappers, a borrowed reference */
  PyObject *classes_capsule;            /* the capsule held by the swig_runtime_data module, a borrowed reference */
  struct SwigPyInterpreterData *next;   /* the next record allocated by the same module */
  swig_module_info *modules;            /* a module in the list of the modules using the types */
  PyObject *module_capsule;             /* the capsule wrapping the module information, if there is one */
  PyTypeObject *object_type;            /* SwigPyObject */
  PyTypeObject *packed_type;            /* SwigPyPacked */
  PyTypeObject *varlink_type;           /* SwigVarLink */
  PyTypeObject *objecttype_type;        /* SwigPyObjectType, the -builtin metaclass */
  PyTypeObject *staticvar_type;         /* SwigPyStaticVar, the -builtin static member variable descriptor */
  PyObject *this_string;                /* the name of the 'this' attribute of a proxy object */
  PyObject *type_cache;                 /* the dict caching the types found by SWIG_Python_TypeQuery() */
  PyObject *container_owner_string;     /* the name of the attribute holding the container of an element (pycontainer.swg) */
} SwigPyInterpreterData;

#define SWIGPY_INTERPRETER_DATA_VERSION 1

/* The runtime data this module last used, kept while the current (sub-)interpreter stays the same */
static SwigPyInterpreterData *Swig_InterpreterData_global = NULL;

/* The runtime data records this module allocated, a reset record being reused for another (sub-)interpreter */
static SwigPyInterpreterData *Swig_InterpreterData_allocated = NULL;

/* Look up the runtime data of the current (sub-)interpreter without creating it. Any exception set is kept. */
SWIGRUNTIME SwigPyInterpreterData *
SWIG_Python_FindInterpreterData(void) {
  SwigPyInterpreterData *interp = 0;
  PyObject *type = 0;
  PyObject *value = 0;
  PyObject *traceback = 0;
  PyObject *module = 0;
  PyObject *modules;
  PyErr_Fetch(&type, &value, &traceback);
  /* Not PyImport_GetModuleDict() nor PyImport_GetModule() before Python 3.9, which are a fatal error once the interpreter has
     cleared its modules */
  modules = PySys_GetObject("modules");
  if (modules)
    SWIG_PyDict_GetItemStringRef(modules, SWIG_RUNTIME_MODULE, &module);
  if (module) {
    PyObject *capsule = PyObject_GetAttrString(module, SWIGPY_INTERPRETER_CAPSULE_ATTR_NAME);
    if (capsule) {
      SwigPyInterpreterData *data = (SwigPyInterpreterData *) PyCapsule_GetPointer(capsule, SWIGPY_INTERPRETER_CAPSULE_NAME);
      /* A record of any version is used, as a second record would hide the classes of the modules using the first */
      if (data && data->id == SWIG_Python_InterpreterId())
        interp = data;
      SWIG_Py_DECREF(capsule);
    }
    SWIG_Py_DECREF(module);
  }
  PyErr_Clear();
  PyErr_Restore(type, value, traceback);
  return interp;
}

/* The runtime data of the current (sub-)interpreter, or NULL if it has none */
SWIGRUNTIME SwigPyInterpreterData *
SWIG_Python_InterpreterData(void) {
  SwigPyInterpreterData *interp = Swig_InterpreterData_global;
  if (!interp || interp->id != SWIG_Python_InterpreterId()) {
    interp = SWIG_Python_FindInterpreterData();
#ifndef SWIG_RUNTIME_HEADER_
    /* Not cached by the header made by -external-runtime, as it is in no list of modules, so SWIG_Python_ClearModule() and
       SWIG_Python_ForgetModule() cannot forget a record that the module allocating it frees */
    if (interp)
      Swig_InterpreterData_global = interp;
#endif
  }
  return interp;
}

/* Set the exception for a (sub-)interpreter with no runtime data and return NULL */
SWIGRUNTIME void *
SWIG_Python_NoInterpreterData(void) {
  if (!PyErr_Occurred())
    PyErr_SetString(PyExc_RuntimeError, "no SWIG runtime data in this interpreter, as no SWIG module was imported into it");
  return NULL;
}

#ifdef SWIGPYTHON_ABI3T
#define SWIGPY_TYPEDATA_OBJECT 0
#define SWIGPY_TYPEDATA_PACKED 1
#define SWIGPY_TYPEDATA_VARLINK 2

/* With the free-threaded stable ABI PyObject is opaque, so the struct of a SwigPyObject, SwigPyPacked or swig_varlinkobject is the
   data (PEP 697) of its type and PyObject_GetTypeData() locates it. The data belongs to the type SWIG made for the (sub-)interpreter,
   so a Python subclass of it, which has no data of its own, needs that type. If it is not known, such as for an object freed after
   the runtime data of its interpreter, or another module made the type, the type of the object is taken to be that type. */
SWIGRUNTIME void *
SWIG_Python_GetTypeData(PyObject *obj, int kind) {
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  PyTypeObject *type = 0;
  if (interp)
    type = kind == SWIGPY_TYPEDATA_OBJECT ? interp->object_type : kind == SWIGPY_TYPEDATA_PACKED ? interp->packed_type : interp->varlink_type;
  if (!type || !PyType_IsSubtype(Py_TYPE(obj), type))
    type = Py_TYPE(obj);
  return PyObject_GetTypeData(obj, type);
}
#endif

SWIGRUNTIME void SWIG_Python_DestroyInterpreterData(PyObject *capsule);
SWIGRUNTIME void SWIG_Python_ReleaseInterpreterClasses(PyObject *classes_capsule);

/* Add the capsule of the runtime data held by the swig_runtime_data module to that module of the current (sub-)interpreter,
   creating it if there is none. 0 on success, -1 with an exception set. */
SWIGRUNTIME int
SWIG_Python_AddInterpreterCapsule(SwigPyInterpreterData *interp) {
  PyObject *classes_capsule = interp->classes_capsule;
  if (classes_capsule) {
    SWIG_Py_INCREF(classes_capsule);
  } else {
    classes_capsule = PyCapsule_New((void *) interp, SWIGPY_INTERPRETER_CAPSULE_NAME, 0);
    if (!classes_capsule)
      return -1;
  }
  if (SWIG_Python_AddRuntimeObject(SWIGPY_INTERPRETER_CAPSULE_ATTR_NAME, classes_capsule) != 0) {
    SWIG_Py_DECREF(classes_capsule);
    return -1;
  }
  if (!interp->classes_capsule) {
    /* The destructor is only set once the capsule is added, so that it does not run if adding the capsule fails */
    SWIG_Py_INCREF(interp->capsule);
    PyCapsule_SetDestructor(classes_capsule, SWIG_Python_ReleaseInterpreterClasses);
    interp->classes_capsule = classes_capsule;
  }
  return 0;
}

/* The runtime data of the current (sub-)interpreter, created if it has none, or NULL with an exception set on failure */
SWIGRUNTIME SwigPyInterpreterData *
SWIG_Python_NewInterpreterData(void) {
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  PyObject *capsule;
#if !defined(SWIGPY_INTERPRETER_IDS)
  /* The (sub-)interpreters cannot be told apart, so each one adds the same capsule, which is destroyed after the last one ends */
  if (interp && !SWIG_Python_FindInterpreterData() && SWIG_Python_AddInterpreterCapsule(interp) != 0)
    return NULL;
#endif
  if (interp)
    return interp;
  interp = Swig_InterpreterData_allocated;
  while (interp && (interp->id != -1 || interp->capsule))
    interp = interp->next;
  if (!interp) {
    interp = (SwigPyInterpreterData *) calloc(1, sizeof(SwigPyInterpreterData));
    if (!interp) {
      PyErr_NoMemory();
      return NULL;
    }
    interp->version = SWIGPY_INTERPRETER_DATA_VERSION;
    interp->id = -1;
    interp->next = Swig_InterpreterData_allocated;
    Swig_InterpreterData_allocated = interp;
  }
  capsule = PyCapsule_New((void *) interp, SWIGPY_INTERPRETER_CAPSULE_NAME, 0);
  if (!capsule)
    return NULL;
  interp->capsule = capsule;
  if (SWIG_Python_AddInterpreterCapsule(interp) != 0) {
    interp->capsule = 0;
    SWIG_Py_DECREF(capsule);
    return NULL;
  }
  /* The destructor is only set once the other capsule holds the capsule, so that it does not run if adding that one fails */
  PyCapsule_SetDestructor(capsule, SWIG_Python_DestroyInterpreterData);
  SWIG_Py_DECREF(capsule);
  interp->id = SWIG_Python_InterpreterId();
  Swig_InterpreterData_global = interp;
  return interp;
}

#ifdef __cplusplus
}
#endif

#ifndef SWIG_HEAPTYPES
/* Ready a static SWIG runtime type copied from type_template, with base as its tp_base if not NULL, and add it to the swig_runtime_data module.
   The type is copied only while it is not ready, so a retry after PyModule_AddObject() failed does not overwrite the readied type. */
SWIGINTERN int
SWIG_Python_ReadyStaticType(PyTypeObject *type, const PyTypeObject *type_template, PyTypeObject *base, const char *name) {
  if (!PyType_HasFeature(type, Py_TPFLAGS_READY)) {
    *type = *type_template;
    if (base)
      type->tp_base = base;
    if (PyType_Ready(type) < 0)
      return -1;
  }
  if (SWIG_Python_AddRuntimeObject(name, (PyObject *)type) != 0)
    return -1;
  SWIG_Py_INCREF((PyObject *)type);
  return 0;
}
#endif

/* Append a value to the result obj */
SWIGINTERN PyObject*
SWIG_Python_AppendOutput(PyObject* result, PyObject* obj, int is_void) {
  if (!result) {
    result = obj;
  } else if (result == Py_None && is_void) {
    SWIG_Py_DECREF(result);
    result = obj;
  } else {
    if (!PyList_Check(result)) {
      PyObject *o2 = result;
      result = PyList_New(1);
      if (result) {
        PyList_SET_ITEM(result, 0, o2);
      } else {
        SWIG_Py_DECREF(obj);
        return o2;
      }
    }
    PyList_Append(result,obj);
    SWIG_Py_DECREF(obj);
  }
  return result;
}

/* Unpack the argument tuple */

SWIGINTERN Py_ssize_t
SWIG_Python_UnpackTuple(PyObject *args, const char *name, Py_ssize_t min, Py_ssize_t max, PyObject **objs)
{
  if (!args) {
    if (!min && !max) {
      return 1;
    } else {
      PyErr_Format(PyExc_TypeError, "%s expected %s%d arguments, got none", 
		   name, (min == max ? "" : "at least "), (int)min);
      return 0;
    }
  }  
  if (!PyTuple_Check(args)) {
    if (min <= 1 && max >= 1) {
      Py_ssize_t i;
      objs[0] = args;
      for (i = 1; i < max; ++i) {
	objs[i] = 0;
      }
      return 2;
    }
    PyErr_SetString(PyExc_SystemError, "UnpackTuple() argument list is not a tuple");
    return 0;
  } else {
    Py_ssize_t l = PyTuple_GET_SIZE(args);
    if (l < min) {
      PyErr_Format(PyExc_TypeError, "%s expected %s%d arguments, got %d", 
		   name, (min == max ? "" : "at least "), (int)min, (int)l);
      return 0;
    } else if (l > max) {
      PyErr_Format(PyExc_TypeError, "%s expected %s%d arguments, got %d", 
		   name, (min == max ? "" : "at most "), (int)max, (int)l);
      return 0;
    } else {
      Py_ssize_t i;
      for (i = 0; i < l; ++i) {
	objs[i] = PyTuple_GET_ITEM(args, i);
      }
      for (; l < max; ++l) {
	objs[l] = 0;
      }
      return i + 1;
    }    
  }
}

SWIGINTERN int
SWIG_Python_CheckNoKeywords(PyObject *kwargs, const char *name) {
  int no_kwargs = 1;
  if (kwargs) {
    assert(PyDict_Check(kwargs));
    if (PyDict_Size(kwargs) > 0) {
      PyErr_Format(PyExc_TypeError, "%s() does not take keyword arguments", name);
      no_kwargs = 0;
    }
  }
  return no_kwargs;
}

/* A functor is a function object with one single object argument */
#define SWIG_Python_CallFunctor(functor, obj)	        PyObject_CallFunctionObjArgs(functor, obj, NULL);

#ifdef __cplusplus
extern "C" {
#endif

/* Python-specific SWIG API */
#define SWIG_newvarlink()                             SWIG_Python_newvarlink()
#define SWIG_addvarlink(p, name, get_attr, set_attr)  SWIG_Python_addvarlink(p, name, get_attr, set_attr)
#define SWIG_InstallConstants(d, constants)           SWIG_Python_InstallConstants(d, constants)
 
/* -----------------------------------------------------------------------------
 * global variable support code.
 * ----------------------------------------------------------------------------- */
 
typedef struct swig_globalvar {   
  char       *name;                  /* Name of global variable */
  PyObject *(*get_attr)(void);       /* Return the current value */
  int       (*set_attr)(PyObject *); /* Set the value */
  struct swig_globalvar *next;
} swig_globalvar;

typedef struct swig_varlinkobject {
#ifndef SWIGPYTHON_ABI3T
  PyObject_HEAD
#endif
  swig_globalvar *vars;
} swig_varlinkobject;

#ifdef SWIGPYTHON_ABI3T
/* Under abi3t, PyObject is opaque, so swig_varlinkobject cannot embed PyObject_HEAD and a
 * PyObject* cannot be reinterpreted as a swig_varlinkobject* by a direct cast. */
#define SWIG_AS_VARLINKOBJECT(obj) ((swig_varlinkobject *)SWIG_Python_GetTypeData((PyObject *)(obj), SWIGPY_TYPEDATA_VARLINK))
#else
#define SWIG_AS_VARLINKOBJECT(obj) ((swig_varlinkobject *)(obj))
#endif

SWIGINTERN PyObject *
SwigVarLink_repr(PyObject *SWIGUNUSEDPARM(v)) {
  return PyUnicode_InternFromString("<Swig global variables>");
}

SWIGINTERN PyObject *
SwigVarLink_str(PyObject *o) {
  swig_varlinkobject *v = SWIG_AS_VARLINKOBJECT(o);
  PyObject *str = PyUnicode_InternFromString("(");
  PyObject *tail;
  PyObject *joined;
  swig_globalvar *var;
  for (var = v->vars; var; var=var->next) {
    tail = PyUnicode_FromString(var->name);
    joined = PyUnicode_Concat(str, tail);
    SWIG_Py_DECREF(str);
    SWIG_Py_DECREF(tail);
    str = joined;
    if (var->next) {
        tail = PyUnicode_InternFromString(", ");
        joined = PyUnicode_Concat(str, tail);
        SWIG_Py_DECREF(str);
        SWIG_Py_DECREF(tail);
        str = joined;
    }
  }
  tail = PyUnicode_InternFromString(")");
  joined = PyUnicode_Concat(str, tail);
  SWIG_Py_DECREF(str);
  SWIG_Py_DECREF(tail);
  str = joined;
  return str;
}

SWIGINTERN void
SwigVarLink_dealloc(PyObject *o) {
  swig_varlinkobject *v = SWIG_AS_VARLINKOBJECT(o);
  PyTypeObject *tp = Py_TYPE(o);
  swig_globalvar *var = v->vars;
  while (var) {
    swig_globalvar *n = var->next;
    free(var->name);
    free(var);
    var = n;
  }
  PyObject_Free(o);
  SWIG_PyType_DeallocRelease(tp);
}

SWIGINTERN PyObject *
SwigVarLink_getattr(PyObject *o, char *n) {
  swig_varlinkobject *v = SWIG_AS_VARLINKOBJECT(o);
  PyObject *res = NULL;
  swig_globalvar *var = v->vars;
  while (var) {
    if (strcmp(var->name,n) == 0) {
      res = (*var->get_attr)();
      break;
    }
    var = var->next;
  }
  if (res == NULL && !PyErr_Occurred()) {
    PyErr_Format(PyExc_AttributeError, "Unknown C global variable '%s'", n);
  }
  return res;
}

SWIGINTERN int
SwigVarLink_setattr(PyObject *o, char *n, PyObject *p) {
  swig_varlinkobject *v = SWIG_AS_VARLINKOBJECT(o);
  int res = 1;
  swig_globalvar *var = v->vars;
  while (var) {
    if (strcmp(var->name,n) == 0) {
      res = (*var->set_attr)(p);
      break;
    }
    var = var->next;
  }
  if (res == 1 && !PyErr_Occurred()) {
    PyErr_Format(PyExc_AttributeError, "Unknown C global variable '%s'", n);
  }
  return res;
}

SWIGINTERN PyTypeObject*
SwigVarLink_TypeOnce(void) {
  static char SwigVarLink_doc[] = "Swig variable link object";
#ifndef SWIG_HEAPTYPES
  static PyTypeObject varlink_type;
  static int type_init = 0;
  if (!type_init) {
    const PyTypeObject type_template = {
      PyVarObject_HEAD_INIT(NULL, 0)
      SWIG_RUNTIME_MODULE ".SwigVarLink", /* tp_name */
      sizeof(swig_varlinkobject),         /* tp_basicsize */
      0,                                  /* tp_itemsize */
      (destructor) SwigVarLink_dealloc,   /* tp_dealloc */
#if PY_VERSION_HEX < 0x030800b4
      (printfunc)0,                       /* tp_print */
#else
      (Py_ssize_t)0,                      /* tp_vectorcall_offset */
#endif
      (getattrfunc) SwigVarLink_getattr,  /* tp_getattr */
      (setattrfunc) SwigVarLink_setattr,  /* tp_setattr */
      0,                                  /* tp_compare */
      (reprfunc) SwigVarLink_repr,        /* tp_repr */
      0,                                  /* tp_as_number */
      0,                                  /* tp_as_sequence */
      0,                                  /* tp_as_mapping */
      0,                                  /* tp_hash */
      0,                                  /* tp_call */
      (reprfunc) SwigVarLink_str,         /* tp_str */
      0,                                  /* tp_getattro */
      0,                                  /* tp_setattro */
      0,                                  /* tp_as_buffer */
      0,                                  /* tp_flags */
      SwigVarLink_doc,                    /* tp_doc */
      0,                                  /* tp_traverse */
      0,                                  /* tp_clear */
      0,                                  /* tp_richcompare */
      0,                                  /* tp_weaklistoffset */
      0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0, /* tp_iter -> tp_weaklist */
      0,                                  /* tp_del */
      0,                                  /* tp_version_tag */
      0,                                  /* tp_finalize */
#if PY_VERSION_HEX >= 0x03080000
      0,                                  /* tp_vectorcall */
#endif
#if (PY_VERSION_HEX >= 0x03080000) && (PY_VERSION_HEX < 0x03090000)
      0,                                  /* tp_print */
#endif
#if PY_VERSION_HEX >= 0x030c0000
      0,                                  /* tp_watched */
#endif
#if PY_VERSION_HEX >= 0x030d00a4
      0,                                  /* tp_versions_used */
#endif
#ifdef COUNT_ALLOCS
      0,                                  /* tp_allocs */
      0,                                  /* tp_frees */
      0,                                  /* tp_maxalloc */
      0,                                  /* tp_prev */
      0                                   /* tp_next */
#endif
    };
    if (SWIG_Python_ReadyStaticType(&varlink_type, &type_template, NULL, "SwigVarLink") != 0)
      return NULL;
    type_init = 1;
  }
  SWIG_Py_INCREF((PyObject *)&varlink_type);
  return &varlink_type;
#else
  PyType_Slot slots[] = {
    { Py_tp_dealloc, (void *)SwigVarLink_dealloc },
    { Py_tp_repr, (void *)SwigVarLink_repr },
    { Py_tp_getattr, (void *)SwigVarLink_getattr },
    { Py_tp_setattr, (void *)SwigVarLink_setattr },
    { Py_tp_str, (void *)SwigVarLink_str },
    { Py_tp_doc, (void *)SwigVarLink_doc },
    { 0, NULL }
  };
#ifdef SWIGPYTHON_ABI3T
  PyType_Spec spec = {
    SWIG_RUNTIME_MODULE ".SwigVarLink",
    -(int)sizeof(swig_varlinkobject),
    0,
    Py_TPFLAGS_DEFAULT,
    slots
  };
  return SWIG_Python_AddRuntimeType("SwigVarLink", PyType_FromMetaclass(NULL, NULL, &spec, NULL));
#else
  PyType_Spec spec = {
    SWIG_RUNTIME_MODULE ".SwigVarLink",
    sizeof(swig_varlinkobject),
    0,
    Py_TPFLAGS_DEFAULT,
    slots
  };
  return SWIG_Python_AddRuntimeType("SwigVarLink", PyType_FromSpec(&spec));
#endif
#endif
}

/* The SwigVarLink type of the current (sub-)interpreter, NULL if it has no runtime data */
SWIGRUNTIME PyTypeObject*
SwigVarLink_Type(void) {
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  if (interp && !interp->varlink_type)
    interp->varlink_type = SwigVarLink_TypeOnce();
  return interp ? interp->varlink_type : 0;
}

/* Create a variable linking object for use later */
SWIGINTERN PyObject *
SWIG_Python_newvarlink(void) {
  PyTypeObject *type = SwigVarLink_Type();
  PyObject *result = type ? (PyObject *)PyObject_New(swig_varlinkobject, type) : (PyObject *) SWIG_Python_NoInterpreterData();
  if (result) {
    SWIG_AS_VARLINKOBJECT(result)->vars = 0;
  }
  return result;
}

SWIGINTERN void 
SWIG_Python_addvarlink(PyObject *p, const char *name, PyObject *(*get_attr)(void), int (*set_attr)(PyObject *p)) {
  swig_varlinkobject *v = SWIG_AS_VARLINKOBJECT(p);
  swig_globalvar *gv = (swig_globalvar *) malloc(sizeof(swig_globalvar));
  if (gv) {
    size_t size = strlen(name)+1;
    gv->name = (char *)malloc(size);
    if (gv->name) {
      memcpy(gv->name, name, size);
      gv->get_attr = get_attr;
      gv->set_attr = set_attr;
      gv->next = v->vars;
      v->vars = gv;
    } else {
      free(gv);
    }
  }
}


/* Create the object holding the global variables of the module in the current (sub-)interpreter */
SWIGINTERN PyObject *
SWIG_globals(void) {
  return SWIG_newvarlink();
}

#ifdef __cplusplus
}
#endif

/* -----------------------------------------------------------------------------
 * Pointer declarations
 * ----------------------------------------------------------------------------- */

/* Flags for new pointer objects */
#define SWIG_POINTER_NOSHADOW       (SWIG_POINTER_OWN      << 1)
#define SWIG_POINTER_NEW            (SWIG_POINTER_NOSHADOW | SWIG_POINTER_OWN)

#define SWIG_POINTER_IMPLICIT_CONV  (SWIG_POINTER_DISOWN   << 1)

#define SWIG_BUILTIN_TP_INIT	    (SWIG_POINTER_OWN << 2)
#define SWIG_BUILTIN_INIT	    (SWIG_BUILTIN_TP_INIT | SWIG_POINTER_OWN)

#ifdef __cplusplus
extern "C" {
#endif

/* The python void return value */

SWIGRUNTIMEINLINE PyObject * 
SWIG_Py_Void(void)
{
  PyObject *none = Py_None;
  SWIG_Py_INCREF(none);
  return none;
}

/* SwigPyClientData, the Python class of a type in a (sub-)interpreter. The clientdata of a swig_type_info starts a list with the
   class data of each interpreter, which is reset rather than freed when the interpreter ends, see the overview at the top of
   this file. Modules built by other SWIG releases with the same SWIG_RUNTIME_VERSION use the same lists, so any change to it
   needs a new SWIG_RUNTIME_VERSION. */

typedef struct SwigPyClientData {
  PyObject *klass;
  PyObject *newraw;
  PyObject *newargs;
  PyObject *destroy;
  int delargs;
  PyTypeObject *pytype;
  SwigPyInterpreterData *interp;   /* the interpreter using the class data, NULL once it is reset */
  struct SwigPyClientData *next;   /* the class data of the type in the next interpreter */
} SwigPyClientData;

/* The class data of a type in a (sub-)interpreter, NULL if the type has no class there */
SWIGRUNTIME SwigPyClientData *
SWIG_Python_InterpreterClientData(swig_type_info *ty, SwigPyInterpreterData *interp) {
  SwigPyClientData *data = (ty && interp) ? (SwigPyClientData *) ty->clientdata : 0;
  while (data && data->interp != interp)
    data = data->next;
  return data;
}

/* The class data of a type in the current (sub-)interpreter, NULL if the type has no class there */
SWIGRUNTIME SwigPyClientData *
SWIG_Python_ClientData(swig_type_info *ty) {
  return (ty && ty->clientdata) ? SWIG_Python_InterpreterClientData(ty, SWIG_Python_InterpreterData()) : 0;
}

/* The -builtin type of a type in the current (sub-)interpreter, NULL if it has none */
SWIGRUNTIME PyTypeObject *
SWIG_Python_BuiltinType(swig_type_info *ty) {
  SwigPyClientData *data = SWIG_Python_ClientData(ty);
  return data ? data->pytype : 0;
}

/* Whether pytype is the -builtin type of a type in any (sub-)interpreter, so not a Python subclass of it. It can be called
   without holding the GIL, as it does not need the current interpreter. */
SWIGRUNTIME int
SWIG_Python_IsBuiltinType(PyTypeObject *pytype, swig_type_info *ty) {
  SwigPyClientData *data = ty ? (SwigPyClientData *) ty->clientdata : 0;
  while (data && data->pytype != pytype)
    data = data->next;
  return data != 0;
}

/* The key in the thread state dict marking that the current thread is calling the class of data to convert an argument to it
   implicitly, which is kept for each thread as other threads can convert arguments meanwhile, even with the GIL */
SWIGRUNTIME PyObject *
SWIG_Python_ImplicitConvKey(SwigPyClientData *data) {
  return PyUnicode_FromFormat("swig_implicitconv %p", (void *)data);
}

/* Whether the current thread is calling the class of data to convert an argument to it implicitly */
SWIGRUNTIME int
SWIG_Python_ImplicitConvRunning(SwigPyClientData *data) {
  PyObject *dict = PyThreadState_GetDict();
  PyObject *key = dict ? SWIG_Python_ImplicitConvKey(data) : 0;
  int running = dict ? -1 : 0;
  if (key) {
    running = PyDict_Contains(dict, key);
    SWIG_Py_DECREF(key);
  }
  if (running < 0) {
    PyErr_Clear();
    running = 0;
  }
  return running;
}

/* Mark that the current thread is calling the class of data to convert an argument to it implicitly. Returns the key of the mark
   for SWIG_Python_ClearImplicitConvRunning(), or NULL with no exception set. */
SWIGRUNTIME PyObject *
SWIG_Python_SetImplicitConvRunning(SwigPyClientData *data) {
  PyObject *dict = PyThreadState_GetDict();
  PyObject *key = dict ? SWIG_Python_ImplicitConvKey(data) : 0;
  if (key && PyDict_SetItem(dict, key, Py_True) != 0) {
    SWIG_Py_DECREF(key);
    key = 0;
  }
  if (!key)
    PyErr_Clear();
  return key;
}

/* Remove the mark set with key, which needs no memory, so it cannot be left set by a MemoryError */
SWIGRUNTIME void
SWIG_Python_ClearImplicitConvRunning(PyObject *key) {
  PyObject *dict = PyThreadState_GetDict();
  if (!dict || PyDict_DelItem(dict, key) != 0)
    PyErr_Clear();
  SWIG_Py_DECREF(key);
}

/* An 'explicit' constructor fails when called to convert an argument implicitly */
SWIGRUNTIMEINLINE int
SWIG_Python_CheckImplicit(swig_type_info *ty)
{
  SwigPyClientData *data = SWIG_Python_ClientData(ty);
  int fail = data ? SWIG_Python_ImplicitConvRunning(data) : 0;
  if (fail)
    PyErr_SetString(PyExc_TypeError, "Implicit conversion is prohibited for explicit constructors.");
  return fail;
}

SWIGRUNTIMEINLINE PyObject *
SWIG_Python_ExceptionType(swig_type_info *desc) {
  SwigPyClientData *data = SWIG_Python_ClientData(desc);
  PyObject *klass = data ? data->klass : 0;
  return (klass ? klass : PyExc_RuntimeError);
}

/* Set the class data from the proxy class obj for the current (sub-)interpreter, 0 on success or -1 with an exception set */
SWIGRUNTIME int
SwigPyClientData_Init(SwigPyClientData *data, PyObject *obj)
{
  /* the klass element */
  data->klass = obj;
  SWIG_Py_INCREF(data->klass);
  /* the newraw method and newargs arguments used to create a new raw instance */
  if (PyObject_IsInstance(obj, (PyObject *)&PyType_Type)) {
    data->newraw = 0;
    SWIG_Py_INCREF(obj);
    data->newargs = obj;
  } else {
    data->newraw = PyObject_GetAttrString(data->klass, "__new__");
    if (data->newraw) {
      data->newargs = PyTuple_New(1);
      if (data->newargs) {
        SWIG_Py_INCREF(obj);
        PyTuple_SET_ITEM(data->newargs, 0, obj);
      } else {
        SWIG_Py_DECREF(data->newraw);
        SWIG_Py_DECREF(data->klass);
        data->newraw = 0;
        data->klass = 0;
        return -1;
      }
    } else {
      SWIG_Py_INCREF(obj);
      data->newargs = obj;
    }
  }
  /* the destroy method, aka as the C++ delete method */
  data->destroy = PyObject_GetAttrString(data->klass, "__swig_destroy__");
  if (PyErr_Occurred()) {
    PyErr_Clear();
    data->destroy = 0;
  }
  if (data->destroy) {
    data->delargs = !(PyCFunction_GET_FLAGS(data->destroy) & METH_O);
  } else {
    data->delargs = 0;
  }
  data->pytype = 0;
  data->interp = SWIG_Python_InterpreterData();
  return 0;
}

SWIGRUNTIME SwigPyClientData *
SwigPyClientData_New(PyObject* obj)
{
  SwigPyClientData *data = obj ? (SwigPyClientData *)calloc(1, sizeof(SwigPyClientData)) : 0;
  if (obj && !data) {
    PyErr_NoMemory();
  } else if (data && SwigPyClientData_Init(data, obj) != 0) {
    free(data);
    data = 0;
  }
  return data;
}

/* Release the class of the class data, keeping its destroy method. The class data holds a reference on a -builtin heap type, not
   on a static type, and klass is then the type itself, not a reference. */
SWIGRUNTIME void
SwigPyClientData_ReleaseClass(SwigPyClientData *data)
{
  PyObject *klass = data->klass;
  PyObject *newraw = data->newraw;
  PyObject *newargs = data->newargs;
  if (data->pytype) {
    PyTypeObject *pytype = data->pytype;
    if (PyType_HasFeature(pytype, Py_TPFLAGS_HEAPTYPE)) {
      data->klass = 0;
      data->pytype = 0;
      SWIG_Py_DECREF((PyObject *)pytype);
    }
    return;
  }
  data->klass = 0;
  data->newraw = 0;
  data->newargs = 0;
  SWIG_Py_XDECREF(klass);
  SWIG_Py_XDECREF(newraw);
  SWIG_Py_XDECREF(newargs);
}

/* Reset the class data, which releases a proxy class, so that another (sub-)interpreter can reuse it */
SWIGRUNTIME void
SwigPyClientData_Clear(SwigPyClientData *data)
{
  PyObject *destroy = data->pytype ? 0 : data->destroy;
  data->destroy = 0;
  data->delargs = 0;
  data->interp = 0;
  SwigPyClientData_ReleaseClass(data);
  data->klass = 0;
  data->pytype = 0;
  SWIG_Py_XDECREF(destroy);
}

/* Call clear for the class data of interp in every type of the list of modules starting with head */
SWIGRUNTIME void
SWIG_Python_ClearInterpreterClientData(SwigPyInterpreterData *interp, swig_module_info *head, void (*clear)(SwigPyClientData *))
{
  swig_module_info *iter = head;
  size_t i;
  if (!head)
    return;
  do {
    for (i = 0; i < iter->size; ++i) {
      SwigPyClientData *data = (SwigPyClientData *) iter->types[i]->clientdata;
      for (; data; data = data->next) {
        if (data->interp == interp)
          clear(data);
      }
    }
    iter = iter->next;
  } while (iter != head);
}

/* The class data of interp in the list starting with data: its own, else a reset one, else a new one added at the end of the
   list. NULL with an exception set if memory runs out. */
SWIGRUNTIME SwigPyClientData *
SWIG_Python_ClientDataEntry(SwigPyClientData *data, SwigPyInterpreterData *interp)
{
  SwigPyClientData *unused = 0;
  for (;; data = data->next) {
    if (data->interp == interp)
      return data;
    if (!data->interp && !unused)
      unused = data;
    if (!data->next)
      break;
  }
  if (!unused) {
    unused = (SwigPyClientData *)calloc(1, sizeof(SwigPyClientData));
    if (!unused)
      PyErr_NoMemory();
    data->next = unused;
  }
  return unused;
}

/* Set the proxy class obj of a type in the current (sub-)interpreter, 0 on success or -1 with an exception set */
SWIGRUNTIME int
SWIG_Python_TypeNewClientData(swig_type_info *ty, PyObject *obj)
{
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  SwigPyClientData *data;
  if (!interp) {
    SWIG_Python_NoInterpreterData();
    return -1;
  }
  /* A type with the class data of an equivalent type, which it was given by SWIG_TypeClientData(), starts a list of its own */
  if (!ty->owndata) {
    data = SwigPyClientData_New(obj);
    if (!data)
      return -1;
    SWIG_TypeNewClientData(ty, data);
    return 0;
  }
  data = SWIG_Python_ClientDataEntry((SwigPyClientData *) ty->clientdata, interp);
  if (!data)
    return -1;
  /* the class can be set again in the same interpreter */
  SwigPyClientData_Clear(data);
  return SwigPyClientData_Init(data, obj);
}

/* Set the -builtin type of a class in the current (sub-)interpreter, in the list of class data starting with data, also using
   the type for implicit conversions if klass is set. The class data takes the reference to a heap type. 0 on success or -1 with
   an exception set. */
SWIGRUNTIME int
SWIG_Python_SetBuiltinClientData(SwigPyClientData *data, PyTypeObject *pytype, int klass)
{
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  PyTypeObject *previous;
  if (!interp) {
    SWIG_Python_NoInterpreterData();
    return -1;
  }
  data = SWIG_Python_ClientDataEntry(data, interp);
  if (!data)
    return -1;
  /* The type set when the module was imported into the interpreter before */
  previous = data->pytype;
  data->pytype = pytype;
  data->klass = klass ? (PyObject *)pytype : 0;
  data->interp = interp;
  if (previous && PyType_HasFeature(previous, Py_TPFLAGS_HEAPTYPE))
    SWIG_Py_DECREF((PyObject *)previous);
  return 0;
}

/* The destructor of the capsule of the runtime data held by the swig_runtime_data module of a (sub-)interpreter, which releases
   the classes of the interpreter when the module is cleared at its end. The class data keeps the destroy method, as an
   owning wrapper can be freed later. */
SWIGRUNTIME void
SWIG_Python_ReleaseInterpreterClasses(PyObject *classes_capsule)
{
  SwigPyInterpreterData *interp = (SwigPyInterpreterData *) PyCapsule_GetPointer(classes_capsule, SWIGPY_INTERPRETER_CAPSULE_NAME);
  PyObject *capsule = interp ? interp->capsule : 0;
  if (!interp)
    return;
  interp->classes_capsule = 0;
  SWIG_Python_ClearInterpreterClientData(interp, interp->modules, SwigPyClientData_ReleaseClass);
  SWIG_Py_XDECREF(capsule);
}

/* The destructor of the capsule of the runtime data held by the owning wrappers of a (sub-)interpreter, which resets the class
   data of the interpreter in every type and releases its runtime types, so that the record can be reused */
SWIGRUNTIME void
SWIG_Python_DestroyInterpreterData(PyObject *capsule)
{
  SwigPyInterpreterData *interp = (SwigPyInterpreterData *) PyCapsule_GetPointer(capsule, SWIGPY_INTERPRETER_CAPSULE_NAME);
  PyObject *module_capsule = interp ? interp->module_capsule : 0;
  PyObject *this_string = interp ? interp->this_string : 0;
  PyObject *type_cache = interp ? interp->type_cache : 0;
  PyObject *container_owner_string = interp ? interp->container_owner_string : 0;
  swig_module_info *head = interp ? interp->modules : 0;
  PyTypeObject *types[5];
  size_t i;
  if (!interp)
    return;
  /* The record is no longer found once its id is reset, so the code run by releasing a class does not use it */
  interp->id = -1;
  interp->capsule = 0;
  interp->modules = 0;
  interp->module_capsule = 0;
  interp->this_string = 0;
  interp->type_cache = 0;
  interp->container_owner_string = 0;
  SWIG_Python_ClearInterpreterClientData(interp, head, SwigPyClientData_Clear);
  types[0] = interp->object_type;
  types[1] = interp->packed_type;
  types[2] = interp->varlink_type;
  types[3] = interp->objecttype_type;
  types[4] = interp->staticvar_type;
  interp->object_type = 0;
  interp->packed_type = 0;
  interp->varlink_type = 0;
  interp->objecttype_type = 0;
  interp->staticvar_type = 0;
  for (i = 0; i < sizeof(types)/sizeof(types[0]); ++i)
    SWIG_Py_XDECREF((PyObject *)types[i]);
  SWIG_Py_XDECREF(this_string);
  SWIG_Py_XDECREF(type_cache);
  SWIG_Py_XDECREF(container_owner_string);
  SWIG_Py_XDECREF(module_capsule);
}

/* =============== SwigPyObject =====================*/

typedef struct {
#ifndef SWIGPYTHON_ABI3T
  PyObject_HEAD
#endif
  void *ptr;
  swig_type_info *ty;
  int own;
  PyObject *next;
  PyObject *swigdict;
  PyObject *weakreflist;
  PyObject *capsule; /* the reference an owning wrapper holds on the capsule of the runtime data of its (sub-)interpreter */
} SwigPyObject;

#ifdef SWIGPYTHON_ABI3T
/* Under abi3t, PyObject is opaque, so SwigPyObject cannot embed PyObject_HEAD and a
 * PyObject* cannot be reinterpreted as a SwigPyObject* by a direct cast. */
#define SWIG_AS_SWIGPYOBJECT(obj) ((SwigPyObject *)SWIG_Python_GetTypeData((PyObject *)(obj), SWIGPY_TYPEDATA_OBJECT))
#else
#define SWIG_AS_SWIGPYOBJECT(obj) ((SwigPyObject *)(obj))
#endif

#ifdef SWIGPYTHON_BUILTIN

SWIGRUNTIME PyObject *
SwigPyObject_get___dict__(PyObject *v, PyObject *SWIGUNUSEDPARM(args))
{
  SwigPyObject *sobj = SWIG_AS_SWIGPYOBJECT(v);

  if (!sobj->swigdict)
    sobj->swigdict = PyDict_New();

  SWIG_Py_XINCREF(sobj->swigdict);
  return sobj->swigdict;
}

#endif

SWIGRUNTIME PyObject *
SwigPyObject_long(PyObject *v)
{
  SwigPyObject *sobj = SWIG_AS_SWIGPYOBJECT(v);
  return PyLong_FromVoidPtr(sobj->ptr);
}

SWIGRUNTIME PyObject *
SwigPyObject_format(const char* fmt, PyObject *v)
{
  PyObject *res = NULL;
  PyObject *args = PyTuple_New(1);
  if (args) {
    PyObject *val = SwigPyObject_long(v);
    if (val) {
      PyObject *ofmt;
      PyTuple_SET_ITEM(args, 0, val);
      ofmt = PyUnicode_FromString(fmt);
      if (ofmt) {
        res = PyUnicode_Format(ofmt,args);
        SWIG_Py_DECREF(ofmt);
      }
    }
    SWIG_Py_DECREF(args);
  }
  return res;
}

SWIGRUNTIME PyObject *
SwigPyObject_oct(PyObject *v)
{
  return SwigPyObject_format("%o",v);
}

SWIGRUNTIME PyObject *
SwigPyObject_hex(PyObject *v)
{
  return SwigPyObject_format("%x",v);
}

SWIGRUNTIME PyObject *
SwigPyObject_repr(PyObject *v)
{
  SwigPyObject *sobj = SWIG_AS_SWIGPYOBJECT(v);
  const char *name = SWIG_TypePrettyName(sobj->ty);
  PyObject *repr = PyUnicode_FromFormat("<Swig Object of type '%s' at %p>", (name ? name : "unknown"), (void *)v);
  if (repr && sobj->next) {
    PyObject *nrep = SwigPyObject_repr(sobj->next);
    if (nrep) {
      PyObject *joined = PyUnicode_Concat(repr, nrep);
      SWIG_Py_DECREF(repr);
      SWIG_Py_DECREF(nrep);
      repr = joined;
    } else {
      SWIG_Py_DECREF(repr);
      repr = NULL;
    }
  }
  return repr;
}

/* We need a version taking two PyObject* parameters so it's a valid
 * PyCFunction to use in SwigPyObject_methods[]. */
SWIGRUNTIME PyObject *
SwigPyObject_repr2(PyObject *v, PyObject *SWIGUNUSEDPARM(args))
{
  return SwigPyObject_repr(v);
}

SWIGRUNTIME int
SwigPyObject_compare(PyObject *v, PyObject *w)
{
  /* tp_compare is only called when both objects have the same type, so
   * the casts are guaranteed to be ok. */
  void *i = SWIG_AS_SWIGPYOBJECT(v)->ptr;
  void *j = SWIG_AS_SWIGPYOBJECT(w)->ptr;
  return (i < j) ? -1 : ((i > j) ? 1 : 0);
}

SWIGRUNTIMEINLINE int SwigPyObject_Check(PyObject *);

/* Rich comparison support */
SWIGRUNTIME PyObject*
SwigPyObject_richcompare(PyObject *v, PyObject *w, int op)
{
  PyObject* res = NULL;
  if (!PyErr_Occurred()) {
    /* Per https://docs.python.org/3/c-api/typeobj.html#c.PyTypeObject.tp_richcompare
     * the first argument is guaranteed to be an instance of SwigPyObject, but the
     * second is not, so we typecheck that one. */
    if ((op != Py_EQ && op != Py_NE) || !SwigPyObject_Check(w)) {
      SWIG_Py_INCREF(Py_NotImplemented);
      return Py_NotImplemented;
    }
    res = PyBool_FromLong( (SwigPyObject_compare(v, w)==0) == (op == Py_EQ) ? 1 : 0);
  }
  return res;
}


SWIGRUNTIME PyTypeObject* SwigPyObject_TypeOnce(void);

/* The SwigPyObject type of the current (sub-)interpreter, NULL if it has no runtime data */
SWIGRUNTIME PyTypeObject*
SwigPyObject_Type(void) {
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  if (interp && !interp->object_type)
    interp->object_type = SwigPyObject_TypeOnce();
  return interp ? interp->object_type : 0;
}

#ifdef Py_LIMITED_API
/* Return 1 if type is the type called name in the SWIG runtime module, or 0 otherwise.
   The module is only looked up when the name matches, which it does not for most types. */
SWIGRUNTIME int
SWIG_Python_IsRuntimeType(PyTypeObject *type, const char *name) {
  int match = 0;
  PyObject *qualname;

  /* SWIG runtime types do not opt in for garbage collection, so we can cheaply
     reject most arguments */
  if (PyType_GetFlags(type) & Py_TPFLAGS_HAVE_GC)
    return 0;

  qualname = SWIG_PyType_GetQualName(type);
  if (qualname) {
    if (PyUnicode_Check(qualname) && PyUnicode_CompareWithASCIIString(qualname, name) == 0) {
      PyObject *modname = SWIG_PyType_GetModuleName(type);
      if (modname) {
        match = PyUnicode_Check(modname) && PyUnicode_CompareWithASCIIString(modname, SWIG_RUNTIME_MODULE) == 0;
        SWIG_Py_DECREF(modname);
      } else {
        PyErr_Clear();
      }
    }
    SWIG_Py_DECREF(qualname);
  } else {
    PyErr_Clear();
  }
  return match;
}
#endif

#if defined(SWIGPYTHON_BUILTIN) && defined(Py_LIMITED_API)
/* The most SwigPyObject types, each made by a different module, whose tp_dealloc is kept in Swig_ObjectDeallocs_global */
#define SWIGPY_OBJECT_DEALLOCS_MAX 8

/* The tp_dealloc of the SwigPyObject type of each (sub-)interpreter this module was imported into, which another module can have made */
static destructor Swig_ObjectDeallocs_global[SWIGPY_OBJECT_DEALLOCS_MAX];

/* Keep the tp_dealloc of the SwigPyObject type object_type in Swig_ObjectDeallocs_global, if it is not there yet and there is room */
SWIGINTERN void
SWIG_Python_AddObjectDealloc(PyTypeObject *object_type) {
  destructor dealloc = (destructor)PyType_GetSlot(object_type, Py_tp_dealloc);
  int i;
  for (i = 0; i < SWIGPY_OBJECT_DEALLOCS_MAX; ++i) {
    if (Swig_ObjectDeallocs_global[i] == dealloc)
      return;
    if (!Swig_ObjectDeallocs_global[i]) {
      Swig_ObjectDeallocs_global[i] = dealloc;
      return;
    }
  }
}

/* Return 1 if type is a SwigPyObject type whose tp_dealloc is kept in Swig_ObjectDeallocs_global, or 0 otherwise. Unlike the name,
   which needs the dict of the type for its __module__, the tp_dealloc of a type is still there when the garbage collector has cleared
   the type before freeing its objects, such as when Python ends. */
SWIGINTERN int
SWIG_Python_IsObjectDealloc(PyTypeObject *type) {
  destructor dealloc = (destructor)PyType_GetSlot(type, Py_tp_dealloc);
  int i;
  for (i = 0; i < SWIGPY_OBJECT_DEALLOCS_MAX && Swig_ObjectDeallocs_global[i]; ++i) {
    if (Swig_ObjectDeallocs_global[i] == dealloc)
      return 1;
  }
  return 0;
}
#endif

SWIGRUNTIMEINLINE int
SwigPyObject_Check(PyObject *obj) {
  /* SwigPyObject_Type() is not used, as it creates the type if it does not exist yet and can set an exception. No object can be of a type not created yet. */
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  PyTypeObject *target_tp = interp ? interp->object_type : 0;
  PyTypeObject *obj_type = Py_TYPE(obj);
#ifdef SWIGPYTHON_BUILTIN
  /* Only builtin types have SwigPyObject as a base type. The base is found without the runtime data for an object of another
     (sub-)interpreter, or one freed after the runtime data of its interpreter, such as by its destructor. */
  if (target_tp && PyType_IsSubtype(obj_type, target_tp))
    return 1;
#ifdef Py_LIMITED_API
  /* SwigPyObject and the classes derived from it are all heap types with the limited API */
  for (; obj_type && PyType_HasFeature(obj_type, Py_TPFLAGS_HEAPTYPE); obj_type = (PyTypeObject *)PyType_GetSlot(obj_type, Py_tp_base)) {
    if (SWIG_Python_IsObjectDealloc(obj_type) || SWIG_Python_IsRuntimeType(obj_type, "SwigPyObject"))
      return 1;
  }
#else
  for (; obj_type; obj_type = obj_type->tp_base) {
    if (strcmp(obj_type->tp_name, SWIG_RUNTIME_MODULE ".SwigPyObject") == 0)
      return 1;
  }
#endif
  return 0;
#else
  /* Check for an exact match to SwigPyObject */
  if (obj_type == target_tp) {
    return 1;
  } else {
    /* Fallback for multiple modules */
#ifdef Py_LIMITED_API
    return SWIG_Python_IsRuntimeType(obj_type, "SwigPyObject");
#else
    return strcmp(obj_type->tp_name, SWIG_RUNTIME_MODULE ".SwigPyObject") == 0;
#endif
  }
#endif
}

SWIGRUNTIME PyObject *
SwigPyObject_New(void *ptr, swig_type_info *ty, int own);

/* The capsule wrapping the module information, which this module adds to the swig_runtime_data module of a (sub-)interpreter */
static PyObject* Swig_Capsule_global = NULL;

/* Change whether a wrapper owns its pointer. An owning wrapper holds a reference on the capsule of the runtime data of its
   (sub-)interpreter, so that the class data it needs, such as for its destructor, is kept until it is freed. The reference
   moves with the ownership, so every change of SwigPyObject::own must go through here. A -builtin class instance needs none,
   as its tp_dealloc, which can be a %feature("python:tp_dealloc") function, does not use the type's clientdata. */
SWIGRUNTIME void
SwigPyObject_SetOwn(SwigPyObject *sobj, int own) {
  PyObject *capsule = sobj->capsule;
  SwigPyInterpreterData *interp;
  sobj->own = own;
  if (own != SWIG_POINTER_OWN) {
    sobj->capsule = 0;
    SWIG_Py_XDECREF(capsule);
    return;
  }
#ifdef SWIGPYTHON_BUILTIN
  if (Py_TYPE((PyObject *)sobj) != SwigPyObject_Type())
    return;
#endif
  interp = capsule ? 0 : SWIG_Python_InterpreterData();
  if (interp && interp->capsule) {
    sobj->capsule = interp->capsule;
    SWIG_Py_INCREF(sobj->capsule);
  }
}

/* Clear the weak references to a wrapper being freed. A free-threaded build calls PyObject_ClearWeakRefs() without first
   reading the list, as another thread freeing a weak reference to the wrapper can be changing it. CPython's own
   FT_CLEAR_WEAKREFS() does the same. */
SWIGRUNTIME void
SwigPyObject_ClearWeakRefs(SwigPyObject *sobj) {
#ifdef Py_GIL_DISABLED
  PyObject_ClearWeakRefs((PyObject *)sobj);
#else
  if (sobj->weakreflist)
    PyObject_ClearWeakRefs((PyObject *)sobj);
#endif
}

/* Set the TypeError reporting the memory leak of the C/C++ object of type ty, as the wrapper owning it has no destructor to call.
   It names the Python class of the wrapper, type, if there is one and its name can be found, otherwise ty. */
SWIGRUNTIME void
SWIG_Python_SetMemoryLeakError(PyTypeObject *type, swig_type_info *ty) {
  PyObject *name = type ? SWIG_PyType_GetFullyQualifiedName(type) : 0;
  if (!name) {
    const char *tyname = SWIG_TypePrettyName(ty);
    PyErr_Clear();
    name = PyUnicode_FromString(tyname ? tyname : "unknown");
  }
  if (name) {
    PyErr_Format(PyExc_TypeError, "Swig detected a memory leak in type '%S': no callable destructor found.", name);
    SWIG_Py_DECREF(name);
  }
}

SWIGRUNTIME void
SwigPyObject_dealloc(PyObject *v)
{
  SwigPyObject *sobj = SWIG_AS_SWIGPYOBJECT(v);
  PyTypeObject *tp = Py_TYPE(v);
  PyObject *next = sobj->next;
  /* Release the capsule last as it must outlive the use of the type's data below. It is taken out of the wrapper first,
     so that the destructor wrapper disowning the wrapper does not release it. */
  PyObject *capsule = sobj->capsule;
  sobj->capsule = 0;
#ifndef SWIGPYTHON_ABI3T
  SwigPyObject_ClearWeakRefs(sobj);
#endif
  if (sobj->own == SWIG_POINTER_OWN) {
    swig_type_info *ty = sobj->ty;
    /* The class data of the interpreter that made the wrapper, which can be freed while another interpreter is current */
    SwigPyInterpreterData *interp =
        capsule ? (SwigPyInterpreterData *) PyCapsule_GetPointer(capsule, SWIGPY_INTERPRETER_CAPSULE_NAME) : SWIG_Python_InterpreterData();
    SwigPyClientData *data = SWIG_Python_InterpreterClientData(ty, interp);
    PyObject *destroy = data ? data->destroy : 0;
    if (destroy) {
      /* destroy is always a VARARGS method */
      PyObject *res;

      /* PyObject_CallFunction() has the potential to silently drop
         the active exception.  In cases of unnamed temporary
         variable or where we just finished iterating over a generator
         StopIteration will be active right now, and this needs to
         remain true upon return from SwigPyObject_dealloc.  So save
         and restore. */
      
      PyObject *type = NULL, *value = NULL, *traceback = NULL;
      PyErr_Fetch(&type, &value, &traceback);

      if (data->delargs) {
        /* we need to create a temporary object to carry the destroy operation */
        PyObject *tmp = SwigPyObject_New(sobj->ptr, ty, 0);
        if (tmp) {
          res = SWIG_Python_CallFunctor(destroy, tmp);
        } else {
          res = 0;
        }
        SWIG_Py_XDECREF(tmp);
      } else {
        PyCFunction meth = PyCFunction_GET_FUNCTION(destroy);
        PyObject *mself = PyCFunction_GET_SELF(destroy);
        res = ((*meth)(mself, v));
      }
      if (!res)
        PyErr_WriteUnraisable(destroy);

      PyErr_Restore(type, value, traceback);

      SWIG_Py_XDECREF(res);
    } 
#if !defined(SWIG_PYTHON_SILENT_MEMLEAK)
    else {
      /* Reported as for a -builtin object by SwigPyBuiltin_destructor_closure(), keeping any exception set */
      PyObject *type = NULL;
      PyObject *value = NULL;
      PyObject *traceback = NULL;
      PyObject *deallocname;
      PyErr_Fetch(&type, &value, &traceback);
      SWIG_Python_SetMemoryLeakError(data ? (PyTypeObject *)data->klass : 0, ty);
      deallocname = PyUnicode_FromString("SwigPyObject_dealloc");
      PyErr_WriteUnraisable(deallocname);
      SWIG_Py_XDECREF(deallocname);
      PyErr_Restore(type, value, traceback);
    }
#endif
  }
  SWIG_Py_XDECREF(next);
  SWIG_Py_XDECREF(sobj->swigdict);
  if (PyType_IS_GC(tp)) {
    PyObject_GC_Del(v);
  } else {
    PyObject_Free(v);
  }
  SWIG_PyType_DeallocRelease(tp);
  SWIG_Py_XDECREF(capsule);
}

SWIGRUNTIME PyObject* 
SwigPyObject_append(PyObject* v, PyObject* next)
{
  SwigPyObject *sobj = SWIG_AS_SWIGPYOBJECT(v);
  if (!SwigPyObject_Check(next)) {
    PyErr_SetString(PyExc_TypeError, "Attempt to append a non SwigPyObject");
    return NULL;
  }
  SWIG_AS_SWIGPYOBJECT(next)->next = sobj->next;
  sobj->next = next;
  SWIG_Py_INCREF(next);
  return SWIG_Py_Void();
}

SWIGRUNTIME PyObject* 
SwigPyObject_next(PyObject* v, PyObject *SWIGUNUSEDPARM(args))
{
  SwigPyObject *sobj = SWIG_AS_SWIGPYOBJECT(v);
  if (sobj->next) {    
    SWIG_Py_INCREF(sobj->next);
    return sobj->next;
  } else {
    return SWIG_Py_Void();
  }
}

SWIGINTERN PyObject*
SwigPyObject_disown(PyObject* v, PyObject *SWIGUNUSEDPARM(args))
{
  SwigPyObject *sobj = SWIG_AS_SWIGPYOBJECT(v);
  SwigPyObject_SetOwn(sobj, 0);
  return SWIG_Py_Void();
}

SWIGINTERN PyObject*
SwigPyObject_acquire(PyObject* v, PyObject *SWIGUNUSEDPARM(args))
{
  SwigPyObject *sobj = SWIG_AS_SWIGPYOBJECT(v);
  SwigPyObject_SetOwn(sobj, SWIG_POINTER_OWN);
  return SWIG_Py_Void();
}

SWIGINTERN PyObject*
SwigPyObject_own(PyObject *v, PyObject *args)
{
  PyObject *val = 0;
  if (!PyArg_UnpackTuple(args, "own", 0, 1, &val)) {
    return NULL;
  } else {
    SwigPyObject *sobj = SWIG_AS_SWIGPYOBJECT(v);
    PyObject *obj = PyBool_FromLong(sobj->own);
    if (val) {
      if (PyObject_IsTrue(val)) {
        SWIG_Py_DECREF(SwigPyObject_acquire(v,args));
      } else {
        SWIG_Py_DECREF(SwigPyObject_disown(v,args));
      }
    } 
    return obj;
  }
}

static PyMethodDef
SwigPyObject_methods[] = {
  {"disown",  SwigPyObject_disown,  METH_NOARGS,  "releases ownership of the pointer"},
  {"acquire", SwigPyObject_acquire, METH_NOARGS,  "acquires ownership of the pointer"},
  {"own",     SwigPyObject_own,     METH_VARARGS, "returns/sets ownership of the pointer"},
  {"append",  SwigPyObject_append,  METH_O,       "appends another 'this' object"},
  {"next",    SwigPyObject_next,    METH_NOARGS,  "returns the next 'this' object"},
  {"__repr__",SwigPyObject_repr2,   METH_NOARGS,  "returns object representation"},
  {0, 0, 0, 0}  
};

SWIGRUNTIME PyTypeObject*
SwigPyObject_TypeOnce(void) {
  static char SwigPyObject_doc[] = "Swig object holding a C/C++ pointer";
#ifndef SWIG_HEAPTYPES
  static PyNumberMethods SwigPyObject_as_number = {
    (binaryfunc)0, /*nb_add*/
    (binaryfunc)0, /*nb_subtract*/
    (binaryfunc)0, /*nb_multiply*/
    (binaryfunc)0, /*nb_remainder*/
    (binaryfunc)0, /*nb_divmod*/
    (ternaryfunc)0,/*nb_power*/
    (unaryfunc)0,  /*nb_negative*/
    (unaryfunc)0,  /*nb_positive*/
    (unaryfunc)0,  /*nb_absolute*/
    (inquiry)0,    /*nb_bool*/
    0,		   /*nb_invert*/
    0,		   /*nb_lshift*/
    0,		   /*nb_rshift*/
    0,		   /*nb_and*/
    0,		   /*nb_xor*/
    0,		   /*nb_or*/
    (unaryfunc)SwigPyObject_long, /*nb_int*/
    0, /*nb_reserved*/
    (unaryfunc)0,                 /*nb_float*/
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 /* nb_inplace_add -> nb_inplace_matrix_multiply */
  };

  static PyTypeObject swigpyobject_type;
  static int type_init = 0;
  if (!type_init) {
    const PyTypeObject type_template = {
      PyVarObject_HEAD_INIT(NULL, 0)
      SWIG_RUNTIME_MODULE ".SwigPyObject",  /* tp_name */
      sizeof(SwigPyObject),                 /* tp_basicsize */
      0,                                    /* tp_itemsize */
      (destructor)SwigPyObject_dealloc,     /* tp_dealloc */
#if PY_VERSION_HEX < 0x030800b4
      (printfunc)0,                         /* tp_print */
#else
      (Py_ssize_t)0,                        /* tp_vectorcall_offset */
#endif
      (getattrfunc)0,                       /* tp_getattr */
      (setattrfunc)0,                       /* tp_setattr */
      0, /* tp_reserved in 3.0.1, tp_compare in 3.0.0 but not used */
      (reprfunc)SwigPyObject_repr,          /* tp_repr */
      &SwigPyObject_as_number,              /* tp_as_number */
      0,                                    /* tp_as_sequence */
      0,                                    /* tp_as_mapping */
      (hashfunc)0,                          /* tp_hash */
      (ternaryfunc)0,                       /* tp_call */
      0,                                    /* tp_str */
      PyObject_GenericGetAttr,              /* tp_getattro */
      0,                                    /* tp_setattro */
      0,                                    /* tp_as_buffer */
      Py_TPFLAGS_DEFAULT,                   /* tp_flags */
      SwigPyObject_doc,                     /* tp_doc */
      0,                                    /* tp_traverse */
      0,                                    /* tp_clear */
      (richcmpfunc)SwigPyObject_richcompare,/* tp_richcompare */
      offsetof(SwigPyObject, weakreflist),  /* tp_weaklistoffset */
      0,                                    /* tp_iter */
      0,                                    /* tp_iternext */
      SwigPyObject_methods,                 /* tp_methods */
      0,                                    /* tp_members */
      0,                                    /* tp_getset */
      0,                                    /* tp_base */
      0,                                    /* tp_dict */
      0,                                    /* tp_descr_get */
      0,                                    /* tp_descr_set */
      0,                                    /* tp_dictoffset */
      0,                                    /* tp_init */
      0,                                    /* tp_alloc */
      0,                                    /* tp_new */
      0,                                    /* tp_free */
      0,                                    /* tp_is_gc */
      0,                                    /* tp_bases */
      0,                                    /* tp_mro */
      0,                                    /* tp_cache */
      0,                                    /* tp_subclasses */
      0,                                    /* tp_weaklist */
      0,                                    /* tp_del */
      0,                                    /* tp_version_tag */
      0,                                    /* tp_finalize */
#if PY_VERSION_HEX >= 0x03080000
      0,                                    /* tp_vectorcall */
#endif
#if (PY_VERSION_HEX >= 0x03080000) && (PY_VERSION_HEX < 0x03090000)
      0,                                    /* tp_print */
#endif
#if PY_VERSION_HEX >= 0x030c0000
      0,                                    /* tp_watched */
#endif
#if PY_VERSION_HEX >= 0x030d00a4
      0,                                    /* tp_versions_used */
#endif
#ifdef COUNT_ALLOCS
      0,                                    /* tp_allocs */
      0,                                    /* tp_frees */
      0,                                    /* tp_maxalloc */
      0,                                    /* tp_prev */
      0                                     /* tp_next */
#endif
    };
    if (SWIG_Python_ReadyStaticType(&swigpyobject_type, &type_template, NULL, "SwigPyObject") != 0)
      return NULL;
    type_init = 1;
  }
  SWIG_Py_INCREF((PyObject *)&swigpyobject_type);
  return &swigpyobject_type;
#else
#ifndef SWIGPYTHON_ABI3T
  static PyMemberDef SwigPyObject_members[] = {
      { (char *)"__dictoffset__", Py_T_PYSSIZET, offsetof(SwigPyObject, swigdict), Py_READONLY, NULL },
      { (char *)"__weaklistoffset__", Py_T_PYSSIZET, offsetof(SwigPyObject, weakreflist), Py_READONLY, NULL },
      { NULL, 0, 0, 0, NULL }
  };
#endif
  PyType_Slot slots[] = {
    { Py_tp_dealloc, (void *)SwigPyObject_dealloc },
    { Py_tp_repr, (void *)SwigPyObject_repr },
    { Py_tp_getattro, (void *)PyObject_GenericGetAttr },
    { Py_tp_doc, (void *)SwigPyObject_doc },
    { Py_tp_richcompare, (void *)SwigPyObject_richcompare },
    { Py_tp_methods, (void *)SwigPyObject_methods },
    { Py_nb_int, (void *)SwigPyObject_long },
#ifndef SWIGPYTHON_ABI3T
    /* Under abi3t, offsetof(SwigPyObject, ...) is relative to the type's opaque
     * "extra data" region, not to the object itself, so it cannot be used here
     * as a __dictoffset__/__weaklistoffset__; dict/weakref support for
     * SwigPyObject is not yet implemented for abi3t. */
    { Py_tp_members, (void *)SwigPyObject_members },
#endif
    { 0, NULL }
  };
#ifdef SWIGPYTHON_ABI3T
  PyType_Spec spec = {
    SWIG_RUNTIME_MODULE ".SwigPyObject",
    -(int)sizeof(SwigPyObject),
    0,
    Py_TPFLAGS_DEFAULT|Py_TPFLAGS_BASETYPE,
    slots
  };
  PyObject *pytype = PyType_FromMetaclass(NULL, NULL, &spec, NULL);
#else
  PyType_Spec spec = {
    SWIG_RUNTIME_MODULE ".SwigPyObject",
    sizeof(SwigPyObject),
    0,
    Py_TPFLAGS_DEFAULT|Py_TPFLAGS_BASETYPE,
    slots
  };
  PyObject *pytype = PyType_FromSpec(&spec);
#endif
#if !defined(Py_LIMITED_API)
/* While this __dictoffset__ is only used with the builtin wrappers, SwigPyObject ought to be
   identical when created for use by proxy class wrappers in case it is shared across multiple modules. */
#if PY_VERSION_HEX < 0x03090000
    /* Workaround as __dictoffset__ and __weaklistoffset__ above are only supported from python-3.9 */
  if (pytype) {
    ((PyTypeObject *)pytype)->tp_dictoffset = offsetof(SwigPyObject, swigdict);
    ((PyTypeObject *)pytype)->tp_weaklistoffset = offsetof(SwigPyObject, weakreflist);
  }
#endif
#endif
  return SWIG_Python_AddRuntimeType("SwigPyObject", pytype);
#endif
}

SWIGRUNTIME PyObject *
SwigPyObject_New(void *ptr, swig_type_info *ty, int own)
{
  PyTypeObject *type = SwigPyObject_Type();
  PyObject *result = type ? (PyObject *)PyObject_New(SwigPyObject, type) : (PyObject *) SWIG_Python_NoInterpreterData();
  if (result) {
    SwigPyObject *sobj = SWIG_AS_SWIGPYOBJECT(result);
    sobj->ptr  = ptr;
    sobj->ty   = ty;
    sobj->next = 0;
    sobj->swigdict = 0;
    sobj->weakreflist = 0;
    sobj->capsule = 0;
    SwigPyObject_SetOwn(sobj, own);
  }
  return result;
}

/* -----------------------------------------------------------------------------
 * Implements a simple Swig Packed type, and use it instead of string
 * ----------------------------------------------------------------------------- */

typedef struct {
#ifndef SWIGPYTHON_ABI3T
  PyObject_HEAD
#endif
  void *pack;
  swig_type_info *ty;
  size_t size;
} SwigPyPacked;

#ifdef SWIGPYTHON_ABI3T
/* As for SWIG_AS_SWIGPYOBJECT: the data of a SwigPyPacked is found with PEP 697 */
#define SWIG_AS_SWIGPYPACKED(obj) ((SwigPyPacked *)SWIG_Python_GetTypeData((PyObject *)(obj), SWIGPY_TYPEDATA_PACKED))
#else
#define SWIG_AS_SWIGPYPACKED(obj) ((SwigPyPacked *)(obj))
#endif

SWIGRUNTIME PyObject *
SwigPyPacked_repr(PyObject *self)
{
  SwigPyPacked *v = SWIG_AS_SWIGPYPACKED(self);
  char result[SWIG_BUFFER_SIZE];
  if (SWIG_PackDataName(result, v->pack, v->size, 0, sizeof(result))) {
    return PyUnicode_FromFormat("<Swig Packed at %s%s>", result, v->ty->name);
  } else {
    return PyUnicode_FromFormat("<Swig Packed %s>", v->ty->name);
  }  
}

SWIGRUNTIME PyObject *
SwigPyPacked_str(PyObject *self)
{
  SwigPyPacked *v = SWIG_AS_SWIGPYPACKED(self);
  char result[SWIG_BUFFER_SIZE];
  if (SWIG_PackDataName(result, v->pack, v->size, 0, sizeof(result))){
    return PyUnicode_FromFormat("%s%s", result, v->ty->name);
  } else {
    return PyUnicode_FromString(v->ty->name);
  }
}

SWIGRUNTIME int
SwigPyPacked_compare(SwigPyPacked *v, SwigPyPacked *w)
{
  size_t i = v->size;
  size_t j = w->size;
  int s = (i < j) ? -1 : ((i > j) ? 1 : 0);
  return s ? s : strncmp((const char *)v->pack, (const char *)w->pack, 2*v->size);
}

SWIGRUNTIME PyTypeObject* SwigPyPacked_TypeOnce(void);

/* The SwigPyPacked type of the current (sub-)interpreter, NULL if it has no runtime data */
SWIGRUNTIME PyTypeObject*
SwigPyPacked_Type(void) {
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  if (interp && !interp->packed_type)
    interp->packed_type = SwigPyPacked_TypeOnce();
  return interp ? interp->packed_type : 0;
}

SWIGRUNTIMEINLINE int
SwigPyPacked_Check(PyObject *obj) {
  /* SwigPyPacked_Type() is not used, as it creates the type if it does not exist yet and can set an exception. No object can be of a type not created yet. */
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  PyTypeObject *target_tp = interp ? interp->packed_type : 0;
  PyTypeObject *obj_type = Py_TYPE(obj);
  /* Check for an exact match to SwigPyPacked */
  if (obj_type == target_tp) {
    return 1;
  } else {
    /* Fallback for multiple modules */
#ifdef Py_LIMITED_API
    return SWIG_Python_IsRuntimeType(obj_type, "SwigPyPacked");
#else
    return strcmp(obj_type->tp_name, SWIG_RUNTIME_MODULE ".SwigPyPacked") == 0;
#endif
  }
}

SWIGRUNTIME void
SwigPyPacked_dealloc(PyObject *v)
{
  PyTypeObject *tp = Py_TYPE(v);
  if (SwigPyPacked_Check(v)) {
    SwigPyPacked *sobj = SWIG_AS_SWIGPYPACKED(v);
    free(sobj->pack);
  }
  PyObject_Free(v);
  SWIG_PyType_DeallocRelease(tp);
}

SWIGRUNTIME PyTypeObject*
SwigPyPacked_TypeOnce(void) {
  static char SwigPyPacked_doc[] = "Swig object holding a C/C++ function pointer";
#ifndef SWIG_HEAPTYPES
  static PyTypeObject swigpypacked_type;
  static int type_init = 0;
  if (!type_init) {
    const PyTypeObject type_template = {
      PyVarObject_HEAD_INIT(NULL, 0)
      SWIG_RUNTIME_MODULE ".SwigPyPacked",  /* tp_name */
      sizeof(SwigPyPacked),                 /* tp_basicsize */
      0,                                    /* tp_itemsize */
      (destructor)SwigPyPacked_dealloc,     /* tp_dealloc */
#if PY_VERSION_HEX < 0x030800b4
      (printfunc)0,                         /* tp_print */
#else
      (Py_ssize_t)0,                        /* tp_vectorcall_offset */
#endif
      (getattrfunc)0,                       /* tp_getattr */
      (setattrfunc)0,                       /* tp_setattr */
      0, /* tp_reserved in 3.0.1 */
      (reprfunc)SwigPyPacked_repr,          /* tp_repr */
      0,                                    /* tp_as_number */
      0,                                    /* tp_as_sequence */
      0,                                    /* tp_as_mapping */
      (hashfunc)0,                          /* tp_hash */
      (ternaryfunc)0,                       /* tp_call */
      (reprfunc)SwigPyPacked_str,           /* tp_str */
      PyObject_GenericGetAttr,              /* tp_getattro */
      0,                                    /* tp_setattro */
      0,                                    /* tp_as_buffer */
      Py_TPFLAGS_DEFAULT,                   /* tp_flags */
      SwigPyPacked_doc,                     /* tp_doc */
      0,                                    /* tp_traverse */
      0,                                    /* tp_clear */
      0,                                    /* tp_richcompare */
      0,                                    /* tp_weaklistoffset */
      0,                                    /* tp_iter */
      0,                                    /* tp_iternext */
      0,                                    /* tp_methods */
      0,                                    /* tp_members */
      0,                                    /* tp_getset */
      0,                                    /* tp_base */
      0,                                    /* tp_dict */
      0,                                    /* tp_descr_get */
      0,                                    /* tp_descr_set */
      0,                                    /* tp_dictoffset */
      0,                                    /* tp_init */
      0,                                    /* tp_alloc */
      0,                                    /* tp_new */
      0,                                    /* tp_free */
      0,                                    /* tp_is_gc */
      0,                                    /* tp_bases */
      0,                                    /* tp_mro */
      0,                                    /* tp_cache */
      0,                                    /* tp_subclasses */
      0,                                    /* tp_weaklist */
      0,                                    /* tp_del */
      0,                                    /* tp_version_tag */
      0,                                    /* tp_finalize */
#if PY_VERSION_HEX >= 0x03080000
      0,                                    /* tp_vectorcall */
#endif
#if (PY_VERSION_HEX >= 0x03080000) && (PY_VERSION_HEX < 0x03090000)
      0,                                    /* tp_print */
#endif
#if PY_VERSION_HEX >= 0x030c0000
      0,                                    /* tp_watched */
#endif
#if PY_VERSION_HEX >= 0x030d00a4
      0,                                    /* tp_versions_used */
#endif
#ifdef COUNT_ALLOCS
      0,                                    /* tp_allocs */
      0,                                    /* tp_frees */
      0,                                    /* tp_maxalloc */
      0,                                    /* tp_prev */
      0                                     /* tp_next */
#endif
    };
    if (SWIG_Python_ReadyStaticType(&swigpypacked_type, &type_template, NULL, "SwigPyPacked") != 0)
      return NULL;
    type_init = 1;
  }
  SWIG_Py_INCREF((PyObject *)&swigpypacked_type);
  return &swigpypacked_type;
#else
  PyType_Slot slots[] = {
    { Py_tp_dealloc, (void *)SwigPyPacked_dealloc },
    { Py_tp_repr, (void *)SwigPyPacked_repr },
    { Py_tp_str, (void *)SwigPyPacked_str },
    { Py_tp_getattro, (void *)PyObject_GenericGetAttr },
    { Py_tp_doc, (void *)SwigPyPacked_doc },
    { 0, NULL }
  };
#ifdef SWIGPYTHON_ABI3T
  PyType_Spec spec = {
    SWIG_RUNTIME_MODULE ".SwigPyPacked",
    -(int)sizeof(SwigPyPacked),
    0,
    Py_TPFLAGS_DEFAULT,
    slots
  };
  return SWIG_Python_AddRuntimeType("SwigPyPacked", PyType_FromMetaclass(NULL, NULL, &spec, NULL));
#else
  PyType_Spec spec = {
    SWIG_RUNTIME_MODULE ".SwigPyPacked",
    sizeof(SwigPyPacked),
    0,
    Py_TPFLAGS_DEFAULT,
    slots
  };
  return SWIG_Python_AddRuntimeType("SwigPyPacked", PyType_FromSpec(&spec));
#endif
#endif
}

SWIGRUNTIME PyObject *
SwigPyPacked_New(void *ptr, size_t size, swig_type_info *ty)
{
  PyTypeObject *type = SwigPyPacked_Type();
  PyObject *result = type ? (PyObject *)PyObject_New(SwigPyPacked, type) : (PyObject *) SWIG_Python_NoInterpreterData();
  if (result) {
    SwigPyPacked *sobj = SWIG_AS_SWIGPYPACKED(result);
    void *pack = malloc(size);
    if (pack) {
      memcpy(pack, ptr, size);
      sobj->pack = pack;
      sobj->ty   = ty;
      sobj->size = size;
    } else {
      sobj->pack = 0;
      SWIG_Py_DECREF(result);
      result = 0;
      PyErr_NoMemory();
    }
  }
  return result;
}

SWIGRUNTIME swig_type_info *
SwigPyPacked_UnpackData(PyObject *obj, void *ptr, size_t size)
{
  if (SwigPyPacked_Check(obj)) {
    SwigPyPacked *sobj = SWIG_AS_SWIGPYPACKED(obj);
    if (sobj->size != size) return 0;
    memcpy(ptr, sobj->pack, size);
    return sobj->ty;
  } else {
    return 0;
  }
}

/* -----------------------------------------------------------------------------
 * pointers/data manipulation
 * ----------------------------------------------------------------------------- */

/* The name of the 'this' attribute in the current (sub-)interpreter, or NULL with an exception set if it has no runtime data */
SWIGRUNTIME PyObject *
SWIG_This(void)
{
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  if (!interp)
    return (PyObject *) SWIG_Python_NoInterpreterData();
  if (!interp->this_string)
    interp->this_string = PyUnicode_FromString("this");
  return interp->this_string;
}

/* Returns a new reference to the 'this' object, a SwigPyObject, or NULL */
SWIGRUNTIME PyObject *
SWIG_Python_GetSwigThisObject(PyObject *pyobj) 
{
  PyObject *obj;

  if (SwigPyObject_Check(pyobj)) {
    SWIG_Py_INCREF(pyobj);
    return pyobj;
  }

#ifdef SWIGPYTHON_BUILTIN
  obj = NULL;
  if (PyWeakref_CheckProxy(pyobj)) {
    /* A proxy passes on getting the 'this' attribute to the object it refers to, which returns itself */
    PyObject *this_string = SWIG_This();
    if (!this_string || SWIG_PyObject_GetOptionalAttr(pyobj, this_string, &obj) < 0)
      PyErr_Clear();
    if (obj && SwigPyObject_Check(obj))
      return obj;
    SWIG_Py_XDECREF(obj);
  }
  return NULL;
#else

  {
    PyObject *this_string = SWIG_This();
    obj = 0;
    if (this_string)
      SWIG_PyObject_GetOptionalAttr(pyobj, this_string, &obj);
  }
  if (!obj) {
    if (PyErr_Occurred()) PyErr_Clear();
    return 0;
  }
  if (!SwigPyObject_Check(obj)) {
    /* a PyObject is called 'this', try to get the 'real this'
       SwigPyObject from it */ 
    PyObject *sthis = SWIG_Python_GetSwigThisObject(obj);
    SWIG_Py_DECREF(obj);
    return sthis;
  }
  return obj;
#endif
}

#ifndef SWIGPYTHON_ABI3T
/* Returns a new reference to the 'this' object, as a SwigPyObject, or NULL. With the free-threaded stable ABI a SwigPyObject is
   not the object, so it cannot be released through this pointer and SWIG_Python_GetSwigThisObject() must be used. */
SWIGRUNTIME SwigPyObject *
SWIG_Python_GetSwigThis(PyObject *pyobj)
{
  return (SwigPyObject *)SWIG_Python_GetSwigThisObject(pyobj);
}
#endif

/* Acquire a pointer value */

SWIGRUNTIME int
SWIG_Python_AcquirePtr(PyObject *obj, int own) {
  if (own == SWIG_POINTER_OWN) {
    PyObject *sthis = SWIG_Python_GetSwigThisObject(obj);
    if (sthis) {
      SwigPyObject *sobj = SWIG_AS_SWIGPYOBJECT(sthis);
      int oldown = sobj->own;
      SwigPyObject_SetOwn(sobj, own);
      SWIG_Py_DECREF(sthis);
      return oldown;
    }
  }
  return 0;
}

/* Convert a pointer value */

SWIGRUNTIME int
SWIG_Python_ConvertPtrAndOwn(PyObject *obj, void **ptr, swig_type_info *ty, int flags, int *own) {
  int res;
  PyObject *sthis = 0;
  SwigPyObject *sobj;
  int implicit_conv = (flags & SWIG_POINTER_IMPLICIT_CONV) != 0;

  if (!obj)
    return SWIG_ERROR;
  if (obj == Py_None && !implicit_conv) {
    if (ptr)
      *ptr = 0;
    return (flags & SWIG_POINTER_NO_NULL) ? SWIG_NullReferenceError : SWIG_OK;
  }

  res = SWIG_ERROR;

  if (SwigPyObject_Check(obj)) {
    /* No reference is taken as destructor wrappers are passed a SwigPyObject that is being deallocated */
    sobj = SWIG_AS_SWIGPYOBJECT(obj);
  } else {
    sthis = SWIG_Python_GetSwigThisObject(obj);
    sobj = sthis ? SWIG_AS_SWIGPYOBJECT(sthis) : 0;
  }
  if (own)
    *own = 0;
  while (sobj) {
    void *vptr = sobj->ptr;
    if (ty) {
      swig_type_info *to = sobj->ty;
      if (to == ty) {
        /* no type cast needed */
        if (ptr) *ptr = vptr;
        break;
      } else {
        swig_cast_info *tc = SWIG_TypeCheck(to->name,ty);
        if (!tc) {
          sobj = sobj->next ? SWIG_AS_SWIGPYOBJECT(sobj->next) : 0;
        } else {
          if (ptr) {
            int newmemory = 0;
            *ptr = SWIG_TypeCast(tc,vptr,&newmemory);
            if (newmemory == SWIG_CAST_NEW_MEMORY) {
              assert(own); /* badly formed typemap which will lead to a memory leak - it must set and use own to delete *ptr */
              if (own)
                *own = *own | SWIG_CAST_NEW_MEMORY;
            }
          }
          break;
        }
      }
    } else {
      if (ptr) *ptr = vptr;
      break;
    }
  }
  if (sobj) {
    if (((flags & SWIG_POINTER_RELEASE) == SWIG_POINTER_RELEASE) && !sobj->own) {
      res = SWIG_ERROR_RELEASE_NOT_OWNED;
    } else {
      if (own)
        *own = *own | sobj->own;
      if (flags & SWIG_POINTER_DISOWN) {
        SwigPyObject_SetOwn(sobj, 0);
      }
      if (flags & SWIG_POINTER_CLEAR) {
        sobj->ptr = 0;
      }
      res = SWIG_OK;
    }
  } else {
    if (implicit_conv) {
      SwigPyClientData *data = SWIG_Python_ClientData(ty);
      PyObject *klass = data ? data->klass : 0;
      PyObject *key = 0;
      /* marked to avoid recursion and to make 'explicit' constructors fail */
      if (klass && !SWIG_Python_ImplicitConvRunning(data) && (key = SWIG_Python_SetImplicitConvRunning(data)) != 0) {
        PyObject *impconv = SWIG_Python_CallFunctor(klass, obj);
        if (PyErr_Occurred()) {
          PyErr_Clear();
          impconv = 0;
        }
        SWIG_Python_ClearImplicitConvRunning(key);
        if (impconv) {
          PyObject *iobj = SWIG_Python_GetSwigThisObject(impconv);
          if (iobj) {
            void *vptr;
            res = SWIG_Python_ConvertPtrAndOwn(iobj, &vptr, ty, 0, 0);
            if (SWIG_IsOK(res)) {
              if (ptr) {
                *ptr = vptr;
                /* transfer the ownership to 'ptr' */
                SwigPyObject_SetOwn(SWIG_AS_SWIGPYOBJECT(iobj), 0);
                res = SWIG_AddCast(res);
                res = SWIG_AddNewMask(res);
              } else {
                res = SWIG_AddCast(res);
              }
            }
            SWIG_Py_DECREF(iobj);
          }
          SWIG_Py_DECREF(impconv);
        }
      }
      if (!SWIG_IsOK(res) && obj == Py_None) {
        if (ptr)
          *ptr = 0;
        if (PyErr_Occurred())
          PyErr_Clear();
        res = SWIG_OK;
      }
    }
  }
  SWIG_Py_XDECREF(sthis);
  return res;
}

/* Convert a function ptr value */

SWIGRUNTIME int
SWIG_Python_ConvertFunctionPtr(PyObject *obj, void **ptr, swig_type_info *ty) {
  if (!PyCFunction_Check(obj)) {
    return SWIG_ConvertPtr(obj, ptr, ty, 0);
  } else {
    void *vptr = 0;
    swig_cast_info *tc;

    /* here we get the method pointer for callbacks */
#ifndef Py_LIMITED_API
    const char *doc = (((PyCFunctionObject *)obj) -> m_ml -> ml_doc);
#else
    PyObject* pystr_doc = PyObject_GetAttrString(obj, "__doc__");
    PyObject *bytes = NULL;
    const char *doc = pystr_doc ? SWIG_PyUnicode_AsUTF8AndSize(pystr_doc, NULL, &bytes) : 0;
#endif
    const char *desc = doc ? strstr(doc, "swig_ptr: ") : 0;
    if (desc)
      desc = ty ? SWIG_UnpackVoidPtr(desc + 10, &vptr, ty->name) : 0;
#ifdef Py_LIMITED_API
    SWIG_Py_XDECREF(bytes);
    SWIG_Py_XDECREF(pystr_doc);
#endif
    if (!desc)
      return SWIG_ERROR;
    tc = SWIG_TypeCheck(desc,ty);
    if (tc) {
      int newmemory = 0;
      *ptr = SWIG_TypeCast(tc,vptr,&newmemory);
      assert(!newmemory); /* newmemory handling not yet implemented */
    } else {
      return SWIG_ERROR;
    }
    return SWIG_OK;
  }
}

/* Convert a packed pointer value */

SWIGRUNTIME int
SWIG_Python_ConvertPacked(PyObject *obj, void *ptr, size_t sz, swig_type_info *ty) {
  swig_type_info *to = SwigPyPacked_UnpackData(obj, ptr, sz);
  if (!to) return SWIG_ERROR;
  if (ty) {
    if (to != ty) {
      /* check type cast? */
      swig_cast_info *tc = SWIG_TypeCheck(to->name,ty);
      if (!tc) return SWIG_ERROR;
    }
  }
  return SWIG_OK;
}  

/* -----------------------------------------------------------------------------
 * Create a new pointer object
 * ----------------------------------------------------------------------------- */

SWIGRUNTIME int
SWIG_Python_SetSwigThis(PyObject *inst, PyObject *swig_this)
{
  PyObject *this_string = SWIG_This();
  return this_string ? PyObject_SetAttr(inst, this_string, swig_this) : -1;
}

/*
  Create a new instance object, without calling __init__, and set the
  'this' attribute.
*/

SWIGRUNTIME PyObject* 
SWIG_Python_NewShadowInstance(SwigPyClientData *data, PyObject *swig_this)
{
  PyObject *inst = 0;
  PyObject *newraw = data->newraw;
  if (newraw) {
    inst = PyObject_Call(newraw, data->newargs, NULL);
    if (inst) {
      if (SWIG_Python_SetSwigThis(inst, swig_this) == -1) {
        SWIG_Py_DECREF(inst);
        inst = 0;
      }
    }
  } else {
    PyObject *empty_args = PyTuple_New(0);
    if (empty_args) {
      PyObject *empty_kwargs = PyDict_New();
      if (empty_kwargs) {
#ifndef Py_LIMITED_API
        newfunc newfn = ((PyTypeObject *)data->newargs)->tp_new;
#else
        newfunc newfn = (newfunc)PyType_GetSlot((PyTypeObject *)data->newargs, Py_tp_new);
#endif
        inst = newfn((PyTypeObject *)data->newargs, empty_args, empty_kwargs);
        SWIG_Py_DECREF(empty_kwargs);
        if (inst) {
          if (SWIG_Python_SetSwigThis(inst, swig_this) == -1) {
            SWIG_Py_DECREF(inst);
            inst = 0;
          }
        }
      }
      SWIG_Py_DECREF(empty_args);
    }
  }
  return inst;
}


SWIGINTERN PyObject *
SWIG_Python_InitShadowInstance(PyObject *args) {
  PyObject *obj[2];
  if (!SWIG_Python_UnpackTuple(args, "swiginit", 2, 2, obj)) {
    return NULL;
  } else {
    PyObject *sthis = NULL;
    /* 'this' is not normally set yet, so we can usually skip the GetSwigThis,
       which is expensive in limited API builds (since it calls
       SWIG_PyObject_GetOptionalAttr which may raise and handle an exception) */
    if (PyObject_HasAttr(obj[0], SWIG_This()))
      sthis = SWIG_Python_GetSwigThisObject(obj[0]);
    if (sthis) {
      SWIG_Py_DECREF(SwigPyObject_append(sthis, obj[1]));
      SWIG_Py_DECREF(sthis);
    } else {
      if (SWIG_Python_SetSwigThis(obj[0], obj[1]) != 0)
        return NULL;
    }
    return SWIG_Py_Void();
  }
}

/* Create a new pointer object */

SWIGRUNTIME PyObject *
SWIG_Python_NewPointerObj(PyObject *self, void *ptr, swig_type_info *type, int flags) {
  SwigPyClientData *clientdata;
  PyObject * robj;
  int own;

  if (!ptr)
    return SWIG_Py_Void();

  clientdata = SWIG_Python_ClientData(type);
  own = (flags & SWIG_POINTER_OWN) ? SWIG_POINTER_OWN : 0;
  /* The -builtin object being initialized, self, needs the class data only when it was initialized before, so that it can be
     initialized after the class data is released at the end of the interpreter, such as by a __del__ method */
  if ((clientdata && clientdata->pytype) || ((flags & SWIG_BUILTIN_TP_INIT) && !SWIG_AS_SWIGPYOBJECT(self)->ptr)) {
    PyObject *newobj_pyobj;
    SwigPyObject *newobj;
    int track = 0;
    if (flags & SWIG_BUILTIN_TP_INIT) {
      newobj_pyobj = self;
      newobj = SWIG_AS_SWIGPYOBJECT(newobj_pyobj);
      if (newobj->ptr) {
#ifndef Py_LIMITED_API
        allocfunc alloc = clientdata->pytype->tp_alloc;
#else
        allocfunc alloc = (allocfunc)PyType_GetSlot(clientdata->pytype, Py_tp_alloc);
#endif
        PyObject *next_self = alloc(clientdata->pytype, 0);
        if (!next_self)
          return SWIG_Py_Void();
        while (newobj->next) {
          newobj_pyobj = newobj->next;
          newobj = SWIG_AS_SWIGPYOBJECT(newobj_pyobj);
        }
        newobj->next = next_self;
        newobj_pyobj = next_self;
        newobj = SWIG_AS_SWIGPYOBJECT(newobj_pyobj);
        newobj->swigdict = 0;
        newobj->weakreflist = 0;
        newobj->capsule = 0;
      }
    } else {
      /* A garbage collected object is tracked once its members are set, as tracking it visits them in a debug build of Python */
      track = PyType_IS_GC(clientdata->pytype);
      newobj_pyobj = (PyObject *)(track ? PyObject_GC_New(SwigPyObject, clientdata->pytype) : PyObject_New(SwigPyObject, clientdata->pytype));
      newobj = newobj_pyobj ? SWIG_AS_SWIGPYOBJECT(newobj_pyobj) : NULL;
      if (newobj) {
        newobj->swigdict = 0;
        newobj->weakreflist = 0;
        newobj->capsule = 0;
      }
    }
    if (newobj) {
      newobj->ptr = ptr;
      newobj->ty = type;
      newobj->own = own;
      newobj->next = 0;
      if (track)
        PyObject_GC_Track(newobj_pyobj);
      return newobj_pyobj;
    }
    return SWIG_Py_Void();
  }

  if (flags & SWIG_BUILTIN_TP_INIT) {
    PyErr_SetString(PyExc_RuntimeError, "cannot initialize a SWIG object again after its class was released");
    return SWIG_Py_Void();
  }

  robj = SwigPyObject_New(ptr, type, own);
  /* The class data has no class once it is released at the end of the interpreter */
  if (robj && clientdata && clientdata->klass && !(flags & SWIG_POINTER_NOSHADOW)) {
    PyObject *inst = SWIG_Python_NewShadowInstance(clientdata, robj);
    SWIG_Py_DECREF(robj);
    robj = inst;
  }
  return robj;
}

/* Create a new packed object */

SWIGRUNTIMEINLINE PyObject *
SWIG_Python_NewPackedObj(void *ptr, size_t sz, swig_type_info *type) {
  return ptr ? SwigPyPacked_New((void *) ptr, sz, type) : SWIG_Py_Void();
}

/* -----------------------------------------------------------------------------*
 *  Get type list 
 * -----------------------------------------------------------------------------*/

#ifdef SWIG_LINK_RUNTIME
void *SWIG_ReturnGlobalTypeList(void *);
#endif

/* The dict caching the types found by SWIG_Python_TypeQuery() in the current (sub-)interpreter, NULL if it has no runtime data */
SWIGRUNTIME PyObject *
SWIG_Python_TypeCache(void) {
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  if (interp && !interp->type_cache)
    interp->type_cache = PyDict_New();
  return interp ? interp->type_cache : 0;
}

/* The capsule wrapping the module information is also kept in the state dict of the main interpreter, so that a module first
   imported into a (sub-)interpreter using no other module joins the list of the modules of the other interpreters, which unifies
   their types. The limited API has no PyInterpreterState_Main() to find the main interpreter and Python before 3.8 has no
   PyInterpreterState_GetDict(). A module then starts a new list, joined to the other list but with its types not unified
   when a module of the other list is imported. The capsule and even the state dict can be created by a sub-interpreter,
   which they then outlive. */
#if !defined(SWIG_LINK_RUNTIME) && !defined(Py_LIMITED_API) && PY_VERSION_HEX >= 0x03080000
# define SWIGPY_PROCESS_CAPSULE
#endif

SWIGRUNTIME swig_module_info *
SWIG_Python_GetModule(void *SWIGUNUSEDPARM(clientdata)) {
#ifdef SWIG_LINK_RUNTIME
  static void *type_pointer = (void *)0;
  /* first check if module already created */
  if (!type_pointer) {
    type_pointer = SWIG_ReturnGlobalTypeList((void *)0);
  }
#else
  void *type_pointer = PyCapsule_Import(SWIGPY_CAPSULE_NAME, 0);
  if (PyErr_Occurred()) {
    PyErr_Clear();
    type_pointer = (void *)0;
  }
#ifdef SWIGPY_PROCESS_CAPSULE
  /* The first module used in a (sub-)interpreter adds the capsule kept in the main interpreter */
  if (!type_pointer) {
    PyObject *dict = PyInterpreterState_GetDict(PyInterpreterState_Main());
    PyObject *capsule = 0;
    if (dict)
      SWIG_PyDict_GetItemStringRef(dict, SWIGPY_CAPSULE_NAME, &capsule);
    if (capsule && PyCapsule_IsValid(capsule, SWIGPY_CAPSULE_NAME)) {
      type_pointer = PyCapsule_GetPointer(capsule, SWIGPY_CAPSULE_NAME);
      if (SWIG_Python_AddRuntimeObject(SWIGPY_CAPSULE_ATTR_NAME, capsule) != 0) {
        SWIG_Py_DECREF(capsule);
        type_pointer = (void *)0;
      }
    } else {
      SWIG_Py_XDECREF(capsule);
    }
    if (PyErr_Occurred())
      PyErr_Clear();
  }
#endif
#endif
  return (swig_module_info *) type_pointer;
}


/* The module_clientdata of a swig_module_info, as SwigPyClientData is the clientdata of a swig_type_info. The module that
   created the capsule wrapping the module information uses it to clear the runtime data of every module using the capsule and
   to make every module in the list of the modules forget the runtime data at the end of Py_FinalizeEx(). Every module must be
   cleared to forget its pointer to the capsule, so the module_clientdata of any version is used. A later release can only add
   members after these and increase SWIGPY_MODULE_CLIENTDATA_VERSION, checking the version before using one. */
typedef struct {
  int version;
  void (*clear)(swig_module_info *swig_module, PyObject *capsule);
  void (*forget)(swig_module_info *swig_module);
} SwigPyModuleClientData;

#define SWIGPY_MODULE_CLIENTDATA_VERSION 1

SWIGRUNTIME SwigPyModuleClientData *
SWIG_Python_GetModuleClientData(swig_module_info *swig_module) {
  return (SwigPyModuleClientData *) swig_module->module_clientdata;
}

#ifndef SWIGPYTHON_BUILTIN
/* Clear the class data of a type and of the equivalent types that SWIG_TypeClientData() gave it to */
SWIGRUNTIME void
SWIG_Python_TypeClearClientData(swig_type_info *ty, void *clientdata) {
  swig_cast_info *head;
  ty->clientdata = 0;
  for (head = ty->cast; head; head = head->next) {
    swig_cast_info *cast;
    for (cast = head; (unsigned int)(cast - head) <= head->value; cast++) {
      if (!cast->converter && cast->type->clientdata == clientdata)
        SWIG_Python_TypeClearClientData(cast->type, clientdata);
    }
  }
}
#endif

/* Whether an interpreter still uses the class data in the list starting with data */
SWIGRUNTIME int
SWIG_Python_ClientDataUsed(SwigPyClientData *data) {
  for (; data; data = data->next) {
    if (data->interp)
      return 1;
  }
  return 0;
}

/* Called for every module in the list of the modules when a capsule wrapping the module information is destroyed, after the
   runtime data of every (sub-)interpreter using the capsule. The module forgets the capsule if it uses it. It also forgets the
   runtime data record it last used, which another module can have allocated and frees. It frees the class data of its types
   that no interpreter uses and the runtime data records it allocated that are reset.
   Without SWIGPY_PROCESS_CAPSULE, another interpreter can still use some of the types through another capsule: the first module
   imported into a sub-interpreter can create a capsule, whose list of modules a module imported into both interpreters then
   joins to the list of the other capsule. The class data that an interpreter still uses and the records still in use are left
   as they are until the other capsule is destroyed. */
SWIGRUNTIME void
SWIG_Python_ClearModule(swig_module_info *swig_module, PyObject *capsule) {
  SwigPyInterpreterData **link = &Swig_InterpreterData_allocated;
  size_t i;
  Swig_InterpreterData_global = NULL;
  if (Swig_Capsule_global == capsule)
    Swig_Capsule_global = NULL;
  for (i = 0; i < swig_module->size; ++i) {
    swig_type_info *ty = swig_module->types[i];
    SwigPyClientData *data = (SwigPyClientData *) ty->clientdata;
    SwigPyClientData *next;
    /* The class data in a list that no interpreter uses is reset, so it is freed without releasing anything */
    if (!data || SWIG_Python_ClientDataUsed(data))
      continue;
#ifdef SWIGPYTHON_BUILTIN
    /* The class data list of a -builtin class starts with a static variable, as no module using the capsule has proxy classes */
    next = data->next;
    data->next = 0;
#else
    if (!ty->owndata)
      continue;
    SWIG_Python_TypeClearClientData(ty, data);
    ty->owndata = 0;
    next = data;
#endif
    while (next) {
      data = next;
      next = data->next;
      free(data);
    }
  }
  while (*link) {
    SwigPyInterpreterData *interp = *link;
    /* A record still in use is kept, as its capsule did not keep the capsule wrapping the module information */
    if (interp->id == -1 && !interp->capsule) {
      *link = interp->next;
      free(interp);
    } else {
      link = &interp->next;
    }
  }
}

/* Called for every module in the list of the modules at the end of Py_FinalizeEx(), once the Python runtime has ended. The
   runtime data is normally cleared by then, but not when an object leaked past Py_FinalizeEx(), such as an owning wrapper whose
   last reference is never released, keeps the capsule wrapping the module information. The module then forgets the Python
   objects it kept without releasing them, as the Python API can no longer be used, so that the next Python runtime neither uses
   nor releases them. A record kept by such an object is left as it is: its capsule is set, so it is neither reused nor freed,
   and no module finds it once the cached record is forgotten. */
SWIGRUNTIME void
SWIG_Python_ForgetModule(swig_module_info *swig_module) {
  size_t i;
  for (i = 0; i < swig_module->size; ++i) {
    swig_type_info *ty = swig_module->types[i];
#ifdef SWIGPYTHON_BUILTIN
    SwigPyClientData *data = (SwigPyClientData *) ty->clientdata;
#else
    SwigPyClientData *data = ty->owndata ? (SwigPyClientData *) ty->clientdata : 0;
#endif
    for (; data; data = data->next) {
      SwigPyClientData *next = data->next;
      memset(data, 0, sizeof(SwigPyClientData));
      data->next = next;
    }
  }
  Swig_InterpreterData_global = NULL;
  Swig_Capsule_global = NULL;
}

/* Set the module_clientdata of a module so that the module that created the capsule can call SWIG_Python_ClearModule() and
   SWIG_Python_ForgetModule() for it */
SWIGRUNTIME void
SWIG_Python_SetModuleClientData(swig_module_info *swig_module) {
  static SwigPyModuleClientData module_clientdata = { SWIGPY_MODULE_CLIENTDATA_VERSION, SWIG_Python_ClearModule, SWIG_Python_ForgetModule };
  swig_module->module_clientdata = &module_clientdata;
}

/* The module whose list of modules SWIG_Python_ForgetModules() goes through, set while the function is registered */
static swig_module_info *Swig_ForgetModules_module = NULL;

/* Registered with Py_AtExit() by the module creating the capsule wrapping the module information, once for each Python runtime,
   which Py_Initialize() sets up and Py_FinalizeEx() tears down, as Py_FinalizeEx() forgets the functions after calling them.
   One function goes through the list of the modules, as Py_AtExit() takes at most 32 functions. */
SWIGRUNTIME void
SWIG_Python_ForgetModules(void) {
  swig_module_info *head = Swig_ForgetModules_module;
  swig_module_info *iter = head;
  Swig_ForgetModules_module = NULL;
  do {
    SwigPyModuleClientData *module_clientdata = SWIG_Python_GetModuleClientData(iter);
    if (module_clientdata)
      module_clientdata->forget(iter);
    iter = iter->next;
  } while (iter != head);
}

SWIGRUNTIME void
SWIG_Python_DestroyModule(PyObject *obj)
{
  swig_module_info *head = (swig_module_info *) PyCapsule_GetPointer(obj, SWIGPY_CAPSULE_NAME);
  swig_module_info *iter = head;
  do {
    SwigPyModuleClientData *module_clientdata = SWIG_Python_GetModuleClientData(iter);
    if (module_clientdata)
      module_clientdata->clear(iter, obj);
    iter = iter->next;
  } while (iter != head);
}

/* Add the capsule wrapping the module information to the swig_runtime_data module of the current (sub-)interpreter. A module
   already loaded into another (sub-)interpreter adds the capsule it uses there, as every (sub-)interpreter shares the types.
   A new capsule is also kept in the state dict of the main interpreter. */
SWIGRUNTIME void
SWIG_Python_SetModule(swig_module_info *swig_module) {
  PyObject *pointer = Swig_Capsule_global;
  if (pointer) {
    SWIG_Py_INCREF(pointer);
    if (SWIG_Python_AddRuntimeObject(SWIGPY_CAPSULE_ATTR_NAME, pointer) != 0)
      SWIG_Py_DECREF(pointer);
    return;
  }
  /* The destructor is only set once the capsule is added, so that it does not run if adding the capsule fails */
  pointer = PyCapsule_New((void *) swig_module, SWIGPY_CAPSULE_NAME, 0);
  if (pointer) {
    if (SWIG_Python_AddRuntimeObject(SWIGPY_CAPSULE_ATTR_NAME, pointer) == 0) {
#ifdef SWIGPY_PROCESS_CAPSULE
      PyObject *dict = PyInterpreterState_GetDict(PyInterpreterState_Main());
      if (dict)
        PyDict_SetItemString(dict, SWIGPY_CAPSULE_NAME, pointer);
#endif
      PyCapsule_SetDestructor(pointer, SWIG_Python_DestroyModule);
      Swig_Capsule_global = pointer;
      if (!Swig_ForgetModules_module && Py_AtExit(SWIG_Python_ForgetModules) == 0)
        Swig_ForgetModules_module = swig_module;
    } else {
      SWIG_Py_DECREF(pointer);
    }
  }
}

/* Use the list of the modules once swig_module is in it. The runtime data of the (sub-)interpreter keeps a module in the list,
   to reach every type, and a reference on the capsule wrapping the module information, so that the capsule outlives it. A
   module loaded after the first one, which created the capsule, keeps the capsule too, so that it adds the capsule to the
   swig_runtime_data module of another (sub-)interpreter importing it. The pointer is borrowed, as in the first module. It is
   forgotten when the capsule is destroyed. Returns 0 on success or -1 with an exception set. */
SWIGRUNTIME int
SWIG_Python_UseModule(SwigPyInterpreterData *interp, swig_module_info *swig_module) {
  PyObject *capsule = SWIG_Python_GetRuntimeObject(SWIGPY_CAPSULE_ATTR_NAME);
#ifdef SWIG_LINK_RUNTIME
  /* SWIG_InitializeModule() does not call SWIG_Python_SetModule() once SWIG_ReturnGlobalTypeList() returns the list of the
     modules, but the capsule is still needed to free the runtime data and to forget it at the end of Py_FinalizeEx() */
  if (!capsule && PyErr_ExceptionMatches(PyExc_AttributeError)) {
    PyErr_Clear();
    SWIG_Python_SetModule(swig_module);
    if (PyErr_Occurred())
      return -1;
    capsule = SWIG_Python_GetRuntimeObject(SWIGPY_CAPSULE_ATTR_NAME);
  }
#endif
  if (!interp->modules)
    interp->modules = swig_module;
  if (!capsule) {
    if (!PyErr_ExceptionMatches(PyExc_AttributeError))
      return -1;
    PyErr_Clear();
    return 0;
  }
  if (!Swig_Capsule_global && PyCapsule_IsValid(capsule, SWIGPY_CAPSULE_NAME))
    Swig_Capsule_global = capsule; /* the swig_runtime_data module holds a reference */
  if (interp->module_capsule) {
    SWIG_Py_DECREF(capsule);
  } else {
    interp->module_capsule = capsule;
  }
  return 0;
}

SWIGRUNTIME swig_type_info *
SWIG_Python_TypeQuery(const char *type)
{
  swig_type_info *descriptor;
  PyObject *cache = SWIG_Python_TypeCache();
  PyObject *obj = 0;
  if (cache)
    SWIG_PyDict_GetItemStringRef(cache, type, &obj);
  if (obj) {
    descriptor = (swig_type_info *) PyCapsule_GetPointer(obj, NULL);
  } else {
    swig_module_info *swig_module = SWIG_GetModule(0);
    descriptor = SWIG_TypeQueryModule(swig_module, swig_module, type);
    if (descriptor && cache) {
      obj = PyCapsule_New((void*) descriptor, NULL, NULL);
      if (obj) PyDict_SetItemString(cache, type, obj);
    }
  }
  SWIG_Py_XDECREF(obj);
  return descriptor;
}

/* 
   For backward compatibility only
*/
#define SWIG_POINTER_EXCEPTION  0
#define SWIG_arg_fail(arg)      SWIG_Python_ArgFail(arg)
#define SWIG_MustGetPtr(p, type, argnum, flags)  SWIG_Python_MustGetPtr(p, type, argnum, flags)

SWIGRUNTIME int
SWIG_Python_AddErrMesg(const char* mesg, int infront)
{  
  if (PyErr_Occurred()) {
    PyObject *type = 0;
    PyObject *value = 0;
    PyObject *traceback = 0;
    PyErr_Fetch(&type, &value, &traceback);
    if (value) {
      PyObject *old_str = PyObject_Str(value);
      PyObject *bytes = NULL;
      const char *tmp = SWIG_PyUnicode_AsUTF8AndSize(old_str, NULL, &bytes);
      const char *errmesg = tmp ? tmp : "Invalid error message";
      SWIG_Py_XINCREF(type);
      PyErr_Clear();
      if (infront) {
	PyErr_Format(type, "%s %s", mesg, errmesg);
      } else {
	PyErr_Format(type, "%s %s", errmesg, mesg);
      }
      SWIG_Py_XDECREF(bytes);
      SWIG_Py_DECREF(old_str);
    }
    return 1;
  } else {
    return 0;
  }
}
  
SWIGRUNTIME int
SWIG_Python_ArgFail(int argnum)
{
  if (PyErr_Occurred()) {
    /* add information about failing argument */
    char mesg[256];
    PyOS_snprintf(mesg, sizeof(mesg), "argument number %d:", argnum);
    return SWIG_Python_AddErrMesg(mesg, 1);
  } else {
    return 0;
  }
}

SWIGRUNTIMEINLINE const char *
SwigPyObject_GetDesc(PyObject *self)
{
  SwigPyObject *v = self ? SWIG_AS_SWIGPYOBJECT(self) : 0;
  swig_type_info *ty = v ? v->ty : 0;
  return ty ? ty->str : "";
}

/* Convert a pointer value, signal an exception on a type mismatch */
SWIGRUNTIME void *
SWIG_Python_MustGetPtr(PyObject *obj, swig_type_info *ty, int SWIGUNUSEDPARM(argnum), int flags) {
  void *result;
  if (SWIG_Python_ConvertPtr(obj, &result, ty, flags) == -1) {
    PyErr_Clear();
  }
  return result;
}

#ifdef SWIGPYTHON_BUILTIN
/* Look up name in the dictionaries of type and its bases in method resolution order, as _PyType_Lookup() does, but return a new reference.
   Return NULL with an exception set only if the look up fails. */
SWIGRUNTIME PyObject *
SWIG_Python_TypeLookup(PyTypeObject *type, PyObject *name) {
#ifdef Py_LIMITED_API
  PyObject *result = NULL;
  PyObject *mro = PyObject_GetAttrString((PyObject *)type, "__mro__");
  Py_ssize_t size = mro ? PyTuple_Size(mro) : -1;
  Py_ssize_t i;
  for (i = 0; i < size && !result; ++i) {
    PyObject *dict = PyObject_GetAttrString(PyTuple_GetItem(mro, i), "__dict__");
    if (!dict)
      break;
    result = PyObject_GetItem(dict, name);
    SWIG_Py_DECREF(dict);
    if (!result) {
      if (!PyErr_ExceptionMatches(PyExc_KeyError))
        break;
      PyErr_Clear();
    }
  }
  SWIG_Py_XDECREF(mro);
  return result;
#else
  PyObject *result = _PyType_Lookup(type, name);
  SWIG_Py_XINCREF(result);
  return result;
#endif
}

SWIGRUNTIME int
SWIG_Python_NonDynamicSetAttr(PyObject *obj, PyObject *name, PyObject *value) {
  PyTypeObject *tp = Py_TYPE(obj);
  PyObject *descr;
  PyObject *encoded_name;
  PyObject *tpname;
  descrsetfunc f;
  int res = -1;

# ifdef Py_USING_UNICODE
  if (PyBytes_Check(name)) {
    name = PyUnicode_Decode(PyBytes_AsString(name), PyBytes_Size(name), NULL, NULL);
    if (!name)
      return -1;
  } else if (!PyUnicode_Check(name))
# else
  if (!PyBytes_Check(name))
# endif
  {
    tpname = SWIG_PyType_GetFullyQualifiedName(Py_TYPE(name));
    PyErr_Format(PyExc_TypeError, "attribute name must be string, not '%S'", tpname);
    SWIG_Py_DECREF(tpname);
    return -1;
  } else {
    SWIG_Py_INCREF(name);
  }

  descr = SWIG_Python_TypeLookup(tp, name);
  if (!descr && PyErr_Occurred())
    goto done;
  f = NULL;
  if (descr != NULL) {
#ifdef Py_LIMITED_API
    f = (descrsetfunc)PyType_GetSlot(Py_TYPE(descr), Py_tp_descr_set);
#else
    f = Py_TYPE(descr)->tp_descr_set;
#endif
  }
  if (!f) {
    if (PyBytes_Check(name)) {
      encoded_name = name;
      SWIG_Py_INCREF(name);
    } else {
      encoded_name = PyUnicode_AsUTF8String(name);
      if (!encoded_name)
        goto done;
    }
    tpname = SWIG_PyType_GetFullyQualifiedName(tp);
    PyErr_Format(PyExc_AttributeError, "'%S' object has no attribute '%s'", tpname, PyBytes_AsString(encoded_name));
    SWIG_Py_DECREF(tpname);
    SWIG_Py_DECREF(encoded_name);
  } else {
    res = f(descr, obj, value);
  }

  done:
  SWIG_Py_XDECREF(descr);
  SWIG_Py_DECREF(name);
  return res;
}
#endif


#ifdef __cplusplus
}
#endif
