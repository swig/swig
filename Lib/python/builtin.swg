#if defined(Py_LIMITED_API) && Py_LIMITED_API+0 < 0x030a0000
#error "-builtin requires Py_LIMITED_API to be 0x030a0000 (Python 3.10) or later"
#endif

#ifdef __cplusplus
extern "C" {
#endif

SWIGINTERN Py_hash_t
SwigPyObject_hash(PyObject *obj) {
  SwigPyObject *sobj = (SwigPyObject *)obj;
  void *ptr = sobj->ptr;
  return (Py_hash_t)ptr;
}

SWIGINTERN Py_hash_t
SWIG_PyNumber_AsPyHash(PyObject *obj) {
  Py_hash_t result = -1;
  if (PyNumber_Check(obj))
    result = PyNumber_AsSsize_t(obj, NULL);
  else
    PyErr_Format(PyExc_TypeError, "Wrong type for hash function");
  return PyErr_Occurred() ? -1 : result;
}

/* The tp_traverse of a -builtin class, visiting the instance dict and the chained objects. It also visits the reference an
   instance holds on its heap type, as Python expects from 3.9 and as subtype_traverse() leaves to a heap base type. */
SWIGINTERN int
SwigPyBuiltin_traverse(PyObject *self, visitproc visit, void *arg) {
  SwigPyObject *sobj = (SwigPyObject *)self;
#if defined(SWIG_HEAPTYPES) && PY_VERSION_HEX >= 0x03090000
  Py_VISIT(Py_TYPE(self));
#endif
  Py_VISIT(sobj->swigdict);
  Py_VISIT(sobj->next);
  return 0;
}

/* Clear the instance dict to break reference cycles. The chained
   SwigPyObjects own C/C++ memory and are freed by tp_dealloc, so they
   are visited but not cleared here. */
SWIGINTERN int
SwigPyBuiltin_clear(PyObject *self) {
  SwigPyObject *sobj = (SwigPyObject *)self;
  Py_CLEAR(sobj->swigdict);
  return 0;
}

SWIGINTERN int
SwigPyBuiltin_BadInit(PyObject *self, PyObject *SWIGUNUSEDPARM(args), PyObject *SWIGUNUSEDPARM(kwds)) {
  PyObject *tpname = SWIG_PyType_GetFullyQualifiedName(Py_TYPE(self));
  PyErr_Format(PyExc_TypeError, "Cannot create new instances of type '%S'", tpname);
  SWIG_Py_DECREF(tpname);
  return -1;
}

typedef struct {
  PyCFunction get;
  PyCFunction set;
} SwigPyGetSet;

SWIGINTERN PyObject *
SwigPyBuiltin_GetterClosure (PyObject *obj, void *closure) {
  SwigPyGetSet *getset;
  PyObject *tuple, *result;
  if (!closure)
    return SWIG_Py_Void();
  getset = (SwigPyGetSet *)closure;
  if (!getset->get)
    return SWIG_Py_Void();
  tuple = PyTuple_New(0);
  assert(tuple);
  result = (*getset->get)(obj, tuple);
  SWIG_Py_DECREF(tuple);
  return result;
}

SWIGINTERN PyObject *
SwigPyBuiltin_FunpackGetterClosure (PyObject *obj, void *closure) {
  SwigPyGetSet *getset;
  PyObject *result;
  if (!closure)
    return SWIG_Py_Void();
  getset = (SwigPyGetSet *)closure;
  if (!getset->get)
    return SWIG_Py_Void();
  result = (*getset->get)(obj, NULL);
  return result;
}

SWIGINTERN int
SwigPyBuiltin_SetterClosure (PyObject *obj, PyObject *val, void *closure) {
  SwigPyGetSet *getset;
  PyObject *tuple, *result;
  if (!closure) {
    PyErr_Format(PyExc_AttributeError, "Missing getset closure");
    return -1;
  }
  if (!val) {
    PyObject *tpname = SWIG_PyType_GetFullyQualifiedName(Py_TYPE(obj));
    PyErr_Format(PyExc_AttributeError, "Illegal member variable deletion in type '%S'", tpname);
    SWIG_Py_DECREF(tpname);
    return -1;
  }
  getset = (SwigPyGetSet *)closure;
  if (!getset->set) {
    PyObject *tpname = SWIG_PyType_GetFullyQualifiedName(Py_TYPE(obj));
    PyErr_Format(PyExc_AttributeError, "Illegal member variable assignment in type '%S'", tpname);
    SWIG_Py_DECREF(tpname);
    return -1;
  }
  tuple = PyTuple_New(1);
  assert(tuple);
  SWIG_Py_INCREF(val);
  PyTuple_SET_ITEM(tuple, 0, val);
  result = (*getset->set)(obj, tuple);
  SWIG_Py_DECREF(tuple);
  SWIG_Py_XDECREF(result);
  return result ? 0 : -1;
}

SWIGINTERN int
SwigPyBuiltin_FunpackSetterClosure (PyObject *obj, PyObject *val, void *closure) {
  SwigPyGetSet *getset;
  PyObject *result;
  if (!closure) {
    PyErr_Format(PyExc_AttributeError, "Missing getset closure");
    return -1;
  }
  if (!val) {
    PyObject *tpname = SWIG_PyType_GetFullyQualifiedName(Py_TYPE(obj));
    PyErr_Format(PyExc_AttributeError, "Illegal member variable deletion in type '%S'", tpname);
    SWIG_Py_DECREF(tpname);
    return -1;
  }
  getset = (SwigPyGetSet *)closure;
  if (!getset->set) {
    PyObject *tpname = SWIG_PyType_GetFullyQualifiedName(Py_TYPE(obj));
    PyErr_Format(PyExc_AttributeError, "Illegal member variable assignment in type '%S'", tpname);
    SWIG_Py_DECREF(tpname);
    return -1;
  }
  result = (*getset->set)(obj, val);
  SWIG_Py_XDECREF(result);
  return result ? 0 : -1;
}

/* A descriptor for a static member variable, which gets and sets it through both the class and its instances */
typedef struct {
  PyObject_HEAD
  PyTypeObject *type;
  PyObject *name;
  PyGetSetDef *getset;
} SwigPyStaticVar;

SWIGINTERN void
SwigPyStaticVar_dealloc(SwigPyStaticVar *descr) {
  PyTypeObject *tp = Py_TYPE((PyObject *)descr);
  PyObject_GC_UnTrack(descr);
  SWIG_Py_XDECREF((PyObject *)descr->type);
  SWIG_Py_XDECREF(descr->name);
  PyObject_GC_Del(descr);
  SWIG_PyType_DeallocRelease(tp);
}

SWIGINTERN PyObject *
SwigPyStaticVar_repr(SwigPyStaticVar *descr) {
  PyObject *tpname = SWIG_PyType_GetFullyQualifiedName(descr->type);
  PyObject *repr = PyUnicode_FromFormat("<class attribute '%S' of type '%S'>", descr->name, tpname);
  SWIG_Py_DECREF(tpname);
  return repr;
}

/* Also visit the reference an instance holds on the heap type SwigPyStaticVar, as Python expects from 3.9.
   Before Python 3.9 subtype_traverse() visits it for a Python subclass too, so it is not visited here. */
SWIGINTERN int
SwigPyStaticVar_traverse(PyObject *self, visitproc visit, void *arg) {
  SwigPyStaticVar *descr = (SwigPyStaticVar *)self;
#if defined(SWIG_HEAPTYPES) && PY_VERSION_HEX >= 0x03090000
  Py_VISIT(Py_TYPE(self));
#endif
  Py_VISIT((PyObject *)descr->type);
  return 0;
}

SWIGINTERN PyObject *
SwigPyStaticVar_get(SwigPyStaticVar *descr, PyObject *obj, PyObject *SWIGUNUSEDPARM(type)) {
  PyObject *tpname;
  if (descr->getset->get != NULL)
    return descr->getset->get(obj, descr->getset->closure);
  tpname = SWIG_PyType_GetFullyQualifiedName(descr->type);
  PyErr_Format(PyExc_AttributeError, "attribute '%S' of '%S' objects is not readable", descr->name, tpname);
  SWIG_Py_DECREF(tpname);
  return NULL;
}

SWIGINTERN int
SwigPyStaticVar_set(SwigPyStaticVar *descr, PyObject *obj, PyObject *value) {
  PyObject *tpname;
  if (descr->getset->set != NULL)
    return descr->getset->set(obj, value, descr->getset->closure);
  tpname = SWIG_PyType_GetFullyQualifiedName(descr->type);
  PyErr_Format(PyExc_AttributeError, "attribute '%S' of '%S' objects is not writable", descr->name, tpname);
  SWIG_Py_DECREF(tpname);
  return -1;
}

SWIGINTERN int
SwigPyObjectType_setattro(PyObject *typeobject, PyObject *name, PyObject *value) {
  PyObject *attribute;
  PyTypeObject *type;
  int res = -1;

  assert(PyType_Check(typeobject));
  type = (PyTypeObject *)typeobject;
  attribute = SWIG_Python_TypeLookup(type, name);
  if (attribute != NULL) {
    /* Implement descriptor functionality, if any */
#ifdef Py_LIMITED_API
    descrsetfunc local_set = (descrsetfunc)PyType_GetSlot(Py_TYPE(attribute), Py_tp_descr_set);
#else
    descrsetfunc local_set = Py_TYPE(attribute)->tp_descr_set;
#endif
    if (local_set == NULL) {
      PyObject *tpname = SWIG_PyType_GetFullyQualifiedName(type);
      PyErr_Format(PyExc_AttributeError, "cannot modify read-only attribute '%S.%S'", tpname, name);
      SWIG_Py_DECREF(tpname);
    } else {
      res = local_set(attribute, (PyObject *)type, value);
    }
    SWIG_Py_DECREF(attribute);
  } else if (!PyErr_Occurred()) {
    PyObject *tpname = SWIG_PyType_GetFullyQualifiedName(type);
    PyErr_Format(PyExc_AttributeError, "type '%S' has no attribute '%S'", tpname, name);
    SWIG_Py_DECREF(tpname);
  }

  return res;
}

SWIGINTERN PyTypeObject*
SwigPyStaticVar_TypeOnce(void) {
  static char SwigPyStaticVar_doc[] = "Swig member static variables";
#ifndef SWIG_HEAPTYPES
  static PyTypeObject staticvar_type;
  static int type_init = 0;
  if (!type_init) {
    const PyTypeObject type_template = {
      PyVarObject_HEAD_INIT(&PyType_Type, 0)
      SWIG_RUNTIME_MODULE ".SwigPyStaticVar",   /* tp_name */
      sizeof(SwigPyStaticVar),                  /* tp_basicsize */
      0,                                        /* tp_itemsize */
      (destructor)SwigPyStaticVar_dealloc,      /* tp_dealloc */
#if PY_VERSION_HEX < 0x030800b4
      (printfunc)0,                             /* tp_print */
#else
      (Py_ssize_t)0,                            /* tp_vectorcall_offset */
#endif
      0,                                        /* tp_getattr */
      0,                                        /* tp_setattr */
      0,                                        /* tp_compare */
      (reprfunc)SwigPyStaticVar_repr,           /* tp_repr */
      0,                                        /* tp_as_number */
      0,                                        /* tp_as_sequence */
      0,                                        /* tp_as_mapping */
      0,                                        /* tp_hash */
      0,                                        /* tp_call */
      0,                                        /* tp_str */
      PyObject_GenericGetAttr,                  /* tp_getattro */
      0,                                        /* tp_setattro */
      0,                                        /* tp_as_buffer */
      Py_TPFLAGS_DEFAULT|Py_TPFLAGS_HAVE_GC|Py_TPFLAGS_BASETYPE, /* tp_flags */
      SwigPyStaticVar_doc,                      /* tp_doc */
      SwigPyStaticVar_traverse,                 /* tp_traverse */
      0,                                        /* tp_clear */
      0,                                        /* tp_richcompare */
      0,                                        /* tp_weaklistoffset */
      0,                                        /* tp_iter */
      0,                                        /* tp_iternext */
      0,                                        /* tp_methods */
      0,                                        /* tp_members */
      0,                                        /* tp_getset */
      0,                                        /* tp_base */
      0,                                        /* tp_dict */
      (descrgetfunc)SwigPyStaticVar_get,        /* tp_descr_get */
      (descrsetfunc)SwigPyStaticVar_set,        /* tp_descr_set */
      0,                                        /* tp_dictoffset */
      0,                                        /* tp_init */
      0,                                        /* tp_alloc */
      0,                                        /* tp_new */
      0,                                        /* tp_free */
      0,                                        /* tp_is_gc */
      0,                                        /* tp_bases */
      0,                                        /* tp_mro */
      0,                                        /* tp_cache */
      0,                                        /* tp_subclasses */
      0,                                        /* tp_weaklist */
      0,                                        /* tp_del */
      0,                                        /* tp_version_tag */
      0,                                        /* tp_finalize */
#if PY_VERSION_HEX >= 0x03080000
      0,                                        /* tp_vectorcall */
#endif
#if (PY_VERSION_HEX >= 0x03080000) && (PY_VERSION_HEX < 0x03090000)
      0,                                        /* tp_print */
#endif
#if PY_VERSION_HEX >= 0x030c0000
      0,                                        /* tp_watched */
#endif
#if PY_VERSION_HEX >= 0x030d00a4
      0,                                        /* tp_versions_used */
#endif
#ifdef COUNT_ALLOCS
      0,                                        /* tp_allocs */
      0,                                        /* tp_frees */
      0,                                        /* tp_maxalloc */
      0,                                        /* tp_prev */
      0                                         /* tp_next */
#endif
    };
    if (SWIG_Python_ReadyStaticType(&staticvar_type, &type_template, NULL, "SwigPyStaticVar") != 0)
      return NULL;
    type_init = 1;
  }
  SWIG_Py_INCREF((PyObject *)&staticvar_type);
  return &staticvar_type;
#else
  PyType_Slot slots[] = {
    { Py_tp_doc, (void *)SwigPyStaticVar_doc},
    { Py_tp_dealloc, (void *)(destructor)SwigPyStaticVar_dealloc },
    { Py_tp_repr, (void *)(reprfunc)SwigPyStaticVar_repr },
    { Py_tp_getattro, (void *)PyObject_GenericGetAttr },
    { Py_tp_traverse, (void *)SwigPyStaticVar_traverse },
    { Py_tp_descr_get, (void *)(descrgetfunc)SwigPyStaticVar_get },
    { Py_tp_descr_set, (void *)(descrsetfunc)SwigPyStaticVar_set },
    { 0, NULL }
  };
  PyType_Spec spec = {
    SWIG_RUNTIME_MODULE ".SwigPyStaticVar",
    sizeof(SwigPyStaticVar),
    0,
    Py_TPFLAGS_DEFAULT|Py_TPFLAGS_HAVE_GC|Py_TPFLAGS_BASETYPE,
    slots
  };
  return SWIG_Python_AddRuntimeType("SwigPyStaticVar", PyType_FromSpec(&spec));
#endif
}

/* The SwigPyStaticVar type of the current (sub-)interpreter, NULL if it has no runtime data */
SWIGRUNTIME PyTypeObject *
SwigPyStaticVar_Type(void) {
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  if (interp && !interp->staticvar_type)
    interp->staticvar_type = SwigPyStaticVar_TypeOnce();
  return interp ? interp->staticvar_type : 0;
}

#ifdef SWIG_HEAPTYPES
/* Release the reference a class holds on its heap metatype, which type_dealloc() does not */
SWIGINTERN void
SwigPyObjectType_dealloc(PyObject *type) {
  PyTypeObject *metatype = Py_TYPE(type);
#ifdef Py_LIMITED_API
  destructor type_dealloc = (destructor)PyType_GetSlot(&PyType_Type, Py_tp_dealloc);
#else
  destructor type_dealloc = PyType_Type.tp_dealloc;
#endif
  type_dealloc(type);
  SWIG_Py_DECREF((PyObject *)metatype);
}

/* Visit the reference a class holds on its heap metatype, which type_traverse() does not.
   Before Python 3.9 subtype_traverse() visits it for a Python subclass of the metatype too, so it is not visited here. */
SWIGINTERN int
SwigPyObjectType_traverse(PyObject *type, visitproc visit, void *arg) {
#ifdef Py_LIMITED_API
  traverseproc type_traverse = (traverseproc)PyType_GetSlot(&PyType_Type, Py_tp_traverse);
#else
  traverseproc type_traverse = PyType_Type.tp_traverse;
#endif
#if PY_VERSION_HEX >= 0x03090000
  Py_VISIT(Py_TYPE(type));
#endif
  return type_traverse(type, visit, arg);
}
#endif

SWIGINTERN PyTypeObject*
SwigPyObjectType_TypeOnce(void) {
  static char SwigPyObjectType_doc[] = "Metaclass for SWIG wrapped types";
#ifndef SWIG_HEAPTYPES
  static PyTypeObject swigpyobjecttype_type;
  static int type_init = 0;
  if (!type_init) {
    const PyTypeObject type_template = {
      PyVarObject_HEAD_INIT(&PyType_Type, 0)
      SWIG_RUNTIME_MODULE ".SwigPyObjectType",  /* tp_name */
      PyType_Type.tp_basicsize,                 /* tp_basicsize */
      0,                                        /* tp_itemsize */
      0,                                        /* tp_dealloc */
#if PY_VERSION_HEX < 0x030800b4
      (printfunc)0,                             /* tp_print */
#else
      (Py_ssize_t)0,                            /* tp_vectorcall_offset */
#endif
      0,                                        /* tp_getattr */
      0,                                        /* tp_setattr */
      0,                                        /* tp_compare */
      0,                                        /* tp_repr */
      0,                                        /* tp_as_number */
      0,                                        /* tp_as_sequence */
      0,                                        /* tp_as_mapping */
      0,                                        /* tp_hash */
      0,                                        /* tp_call */
      0,                                        /* tp_str */
      0,                                        /* tp_getattro */
      SwigPyObjectType_setattro,                /* tp_setattro */
      0,                                        /* tp_as_buffer */
      Py_TPFLAGS_DEFAULT|Py_TPFLAGS_BASETYPE,   /* tp_flags */
      SwigPyObjectType_doc,                     /* tp_doc */
      0,                                        /* tp_traverse */
      0,                                        /* tp_clear */
      0,                                        /* tp_richcompare */
      0,                                        /* tp_weaklistoffset */
      0,                                        /* tp_iter */
      0,                                        /* tp_iternext */
      0,                                        /* tp_methods */
      0,                                        /* tp_members */
      0,                                        /* tp_getset */
      0,                                        /* tp_base */
      0,                                        /* tp_dict */
      0,                                        /* tp_descr_get */
      0,                                        /* tp_descr_set */
      0,                                        /* tp_dictoffset */
      0,                                        /* tp_init */
      0,                                        /* tp_alloc */
      0,                                        /* tp_new */
      0,                                        /* tp_free */
      0,                                        /* tp_is_gc */
      0,                                        /* tp_bases */
      0,                                        /* tp_mro */
      0,                                        /* tp_cache */
      0,                                        /* tp_subclasses */
      0,                                        /* tp_weaklist */
      0,                                        /* tp_del */
      0,                                        /* tp_version_tag */
      0,                                        /* tp_finalize */
#if PY_VERSION_HEX >= 0x03080000
      0,                                        /* tp_vectorcall */
#endif
#if (PY_VERSION_HEX >= 0x03080000) && (PY_VERSION_HEX < 0x03090000)
      0,                                        /* tp_print */
#endif
#if PY_VERSION_HEX >= 0x030c0000
      0,                                        /* tp_watched */
#endif
#if PY_VERSION_HEX >= 0x030d00a4
      0,                                        /* tp_versions_used */
#endif
#ifdef COUNT_ALLOCS
      0,                                        /* tp_allocs */
      0,                                        /* tp_frees */
      0,                                        /* tp_maxalloc */
      0,                                        /* tp_prev */
      0                                         /* tp_next */
#endif
    };
    if (SWIG_Python_ReadyStaticType(&swigpyobjecttype_type, &type_template, &PyType_Type, "SwigPyObjectType") != 0)
      return NULL;
    type_init = 1;
  }
  SWIG_Py_INCREF((PyObject *)&swigpyobjecttype_type);
  return &swigpyobjecttype_type;
#else
  PyType_Slot slots[] = {
    { Py_tp_dealloc, (void *)SwigPyObjectType_dealloc },
    { Py_tp_traverse, (void *)SwigPyObjectType_traverse },
#ifdef Py_LIMITED_API
    { Py_tp_clear, PyType_GetSlot(&PyType_Type, Py_tp_clear) },
#else
    { Py_tp_clear, (void *)PyType_Type.tp_clear },
#endif
    { Py_tp_setattro, (void *)SwigPyObjectType_setattro },
    { Py_tp_doc, (void *)SwigPyObjectType_doc},
    { Py_tp_base, (void *)&PyType_Type},
    { 0, NULL }
  };
  PyType_Spec spec = {
    SWIG_RUNTIME_MODULE ".SwigPyObjectType",
    0, /* Inherits the size of 'type' */
    0,
    Py_TPFLAGS_DEFAULT|Py_TPFLAGS_HAVE_GC|Py_TPFLAGS_BASETYPE,
    slots
  };
  return SWIG_Python_AddRuntimeType("SwigPyObjectType", PyType_FromSpec(&spec));
#endif
}

/* The SwigPyObjectType metaclass of the current (sub-)interpreter, NULL if it has no runtime data */
SWIGRUNTIME PyTypeObject *
SwigPyObjectType_Type(void) {
  SwigPyInterpreterData *interp = SWIG_Python_InterpreterData();
  if (interp && !interp->objecttype_type)
    interp->objecttype_type = SwigPyObjectType_TypeOnce();
  return interp ? interp->objecttype_type : 0;
}

SWIGINTERN SwigPyStaticVar *
SwigPyStaticVar_new_getset(PyTypeObject *type, PyGetSetDef *getset) {

  SwigPyStaticVar *descr;
  descr = (SwigPyStaticVar *)PyType_GenericAlloc(SwigPyStaticVar_Type(), 0);
  if (!descr)
    return NULL;
  SWIG_Py_XINCREF((PyObject *)type);
  descr->type = type;
  descr->name = PyUnicode_InternFromString(getset->name);
  descr->getset = getset;
  if (descr->name == NULL) {
    SWIG_Py_DECREF((PyObject *)descr);
    descr = NULL;
  }
  return descr;
}

SWIGINTERN PyObject *
SwigPyBuiltin_InitBases(PyTypeObject **bases) {
  Py_ssize_t base_count = 0;
  PyTypeObject **b;
  PyObject *tuple;
  Py_ssize_t i;

  if (!bases[0]) {
    bases[0] = SwigPyObject_Type();
    bases[1] = NULL;
  }
  for (b = bases; *b != NULL; ++b)
    ++base_count;
  tuple = PyTuple_New(base_count);
  if (!tuple)
    return NULL;
  for (i = 0; i < base_count; ++i) {
    SWIG_Py_INCREF((PyObject *)bases[i]);
    PyTuple_SET_ITEM(tuple, i, (PyObject *)bases[i]);
  }
  return tuple;
}

SWIGINTERN PyObject *
SwigPyBuiltin_ThisClosure (PyObject *self, void *SWIGUNUSEDPARM(closure)) {
  PyObject *result;
  result = (PyObject *)SWIG_Python_GetSwigThis(self);
  return result;
}

/* A new dict for a class, holding the 'this' and 'thisown' attributes of a SwigPyObject, or NULL with an exception set */
SWIGINTERN PyObject *
SwigPyBuiltin_NewClassDict(void) {
  static PyGetSetDef this_getset_def = {
    (char *)"this", &SwigPyBuiltin_ThisClosure, NULL, NULL, NULL
  };
  static SwigPyGetSet thisown_getset_closure = {
    SwigPyObject_own,
    SwigPyObject_own
  };
  static PyGetSetDef thisown_getset_def = {
    (char *)"thisown", SwigPyBuiltin_GetterClosure, SwigPyBuiltin_SetterClosure, NULL, &thisown_getset_closure
  };
  PyObject *dict = PyDict_New();
  PyObject *this_descr = dict ? PyDescr_NewGetSet(SwigPyObject_Type(), &this_getset_def) : 0;
  PyObject *thisown_descr = this_descr ? PyDescr_NewGetSet(SwigPyObject_Type(), &thisown_getset_def) : 0;
  if (!thisown_descr || PyDict_SetItemString(dict, "this", this_descr) != 0 || PyDict_SetItemString(dict, "thisown", thisown_descr) != 0) {
    SWIG_Py_XDECREF(dict);
    dict = 0;
  }
  SWIG_Py_XDECREF(this_descr);
  SWIG_Py_XDECREF(thisown_descr);
  return dict;
}

#ifdef SWIG_HEAPTYPES
/* Add the items in dict to the dictionary of the class type. With the limited API they are set with the 'tp_setattro' function of 'type',
   as the metaclass of a derived class is already SwigPyObjectType from Python 3.12 and its 'tp_setattro' function only sets existing attributes. */
SWIGINTERN int
SwigPyBuiltin_MergeTypeDict(PyTypeObject *type, PyObject *dict) {
#ifdef Py_LIMITED_API
  setattrofunc type_setattro = (setattrofunc)PyType_GetSlot(&PyType_Type, Py_tp_setattro);
  Py_ssize_t pos = 0;
  PyObject *key;
  PyObject *value;
  if (!type_setattro)
    return -1;
  while (PyDict_Next(dict, &pos, &key, &value)) {
    if (type_setattro((PyObject *)type, key, value) != 0)
      return -1;
  }
  return 0;
#else
  return PyDict_Merge(type->tp_dict, dict, 1);
#endif
}
#endif

/* Make metatype the metaclass of type, which then holds a reference on a heap metatype */
SWIGINTERN void
SwigPyBuiltin_SetMetaType(PyTypeObject *type, PyTypeObject *metatype)
{
  PyTypeObject *old = Py_TYPE((PyObject *)type);
  if (old == metatype)
    return;
  if (PyType_HasFeature(metatype, Py_TPFLAGS_HEAPTYPE))
    SWIG_Py_INCREF((PyObject *)metatype);
#if PY_VERSION_HEX >= 0x030900a4
  Py_SET_TYPE((PyObject *)type, metatype);
#else
  Py_TYPE(type) = metatype;
#endif
  if (old && PyType_HasFeature(old, Py_TPFLAGS_HEAPTYPE))
    SWIG_Py_DECREF((PyObject *)old);
}

/* Add the -builtin type pytype of a class, NULL if creating it failed, to the module m and its public interface. Also set the
   class data of the type in the current (sub-)interpreter, which takes the reference to pytype, using the type for implicit
   conversions if klass is set. 0 on success or -1 with an exception set. */
SWIGINTERN int
SwigPyBuiltin_AddType(PyObject *m, PyObject *public_interface, const char *name, PyTypeObject *pytype, SwigPyClientData *data, int klass)
{
  if (!pytype || SWIG_Python_SetBuiltinClientData(data, pytype, klass) != 0)
    return -1;
  SWIG_Py_INCREF((PyObject *)pytype);
  if (PyModule_AddObject(m, name, (PyObject *)pytype) != 0) {
    SWIG_Py_DECREF((PyObject *)pytype);
    return -1;
  }
  return SwigPyBuiltin_AddPublicSymbol(public_interface, name);
}

/* Add the value of the read only global variable name of the cvar object, globals, to the module dict md and its public
   interface. 0 on success or -1 with an exception set. */
SWIGINTERN int
SwigPyBuiltin_AddImmutableGlobal(PyObject *md, PyObject *public_interface, PyObject *globals, const char *name)
{
  PyObject *value = PyObject_GetAttrString(globals, name);
  int res = value ? PyDict_SetItemString(md, name, value) : -1;
  SWIG_Py_XDECREF(value);
  return res == 0 ? SwigPyBuiltin_AddPublicSymbol(public_interface, name) : -1;
}

/* Start of callback function macros for use in PyTypeObject */

typedef PyObject *(*SwigPyWrapperFunction)(PyObject *, PyObject *);

#define SWIGPY_UNARYFUNC_CLOSURE(wrapper)		\
SWIGINTERN PyObject *					\
wrapper##_unaryfunc_closure(PyObject *a) {		\
  return SwigPyBuiltin_unaryfunc_closure(wrapper, a);	\
}
SWIGINTERN PyObject *
SwigPyBuiltin_unaryfunc_closure(SwigPyWrapperFunction wrapper, PyObject *a) {
  return wrapper(a, NULL);
}

#define SWIGPY_DESTRUCTOR_CLOSURE(wrapper)			\
SWIGINTERN void							\
wrapper##_destructor_closure(PyObject *a) {			\
    SwigPyBuiltin_destructor_closure(wrapper, #wrapper, a);	\
}
SWIGINTERN void
SwigPyBuiltin_destructor_closure(SwigPyWrapperFunction wrapper, const char *wrappername, PyObject *a) {
  SwigPyObject *sobj;
  PyTypeObject *tp = Py_TYPE(a);
  sobj = (SwigPyObject *)a;
  if (PyType_IS_GC(tp))
    PyObject_GC_UnTrack(a);
  SwigPyObject_ClearWeakRefs(sobj);
  SWIG_Py_XDECREF(sobj->swigdict);
  if (sobj->own) {
    PyObject *o;
    PyObject *type = 0, *value = 0, *traceback = 0;
    PyErr_Fetch(&type, &value, &traceback);
    o = wrapper(a, NULL);
    if (!o) {
      PyObject *deallocname = PyUnicode_FromString(wrappername);
      PyErr_WriteUnraisable(deallocname);
      SWIG_Py_DECREF(deallocname);
    }
    PyErr_Restore(type, value, traceback);
    SWIG_Py_XDECREF(o);
  }
  SwigPyObject_ReleaseChain(sobj->next);
  if (PyType_IS_GC(tp)) {
    PyObject_GC_Del(a);
  } else {
    PyObject_Free(a);
  }
  SWIG_PyType_DeallocRelease(tp);
}

/* The destructor wrapper of a class whose destructor is not public. The C/C++ object cannot be deleted, so an owning object
   is reported as a memory leak by a TypeError, which SwigPyBuiltin_destructor_closure() passes to PyErr_WriteUnraisable(). */
SWIGINTERN PyObject *
SwigPyBuiltin_BadDestructor(PyObject *self, PyObject *SWIGUNUSEDPARM(args)) {
#if !defined(SWIG_PYTHON_SILENT_MEMLEAK)
  SWIG_Python_SetMemoryLeakError(Py_TYPE(self), ((SwigPyObject *)self)->ty);
  return NULL;
#else
  (void)self;
  return SWIG_Py_Void();
#endif
}

/* The tp_dealloc of a class whose destructor is not public */
SWIGINTERN void
SwigPyBuiltin_BadDealloc(PyObject *obj) {
  SwigPyBuiltin_destructor_closure(SwigPyBuiltin_BadDestructor, "SwigPyBuiltin_BadDestructor", obj);
}

#define SWIGPY_INQUIRY_CLOSURE(wrapper)			\
SWIGINTERN int						\
wrapper##_inquiry_closure(PyObject *a) {		\
  return SwigPyBuiltin_inquiry_closure(wrapper, a);	\
}
SWIGINTERN int
SwigPyBuiltin_inquiry_closure(SwigPyWrapperFunction wrapper, PyObject *a) {
  PyObject *pyresult;
  int result;
  pyresult = wrapper(a, NULL);
  result = pyresult && PyObject_IsTrue(pyresult) ? 1 : 0;
  SWIG_Py_XDECREF(pyresult);
  return result;
}

#define SWIGPY_GETITERFUNC_CLOSURE(wrapper)		\
SWIGINTERN PyObject *					\
wrapper##_getiterfunc_closure(PyObject *a) {		\
  return SwigPyBuiltin_getiterfunc_closure(wrapper, a);	\
}
SWIGINTERN PyObject *
SwigPyBuiltin_getiterfunc_closure(SwigPyWrapperFunction wrapper, PyObject *a) {
  return wrapper(a, NULL);
}

#define SWIGPY_BINARYFUNC_CLOSURE(wrapper)			\
SWIGINTERN PyObject *						\
wrapper##_binaryfunc_closure(PyObject *a, PyObject *b) {	\
  return wrapper(a, b);						\
}

#define SWIGPY_INPLACE_BINARYFUNC_CLOSURE(wrapper)		\
SWIGINTERN PyObject *						\
wrapper##_inplace_binaryfunc_closure(PyObject *a, PyObject *b) {	\
  PyObject *result; \
  SwigPyObject *sobj; \
  result = wrapper(a, b); \
  if (result) { \
    sobj = SWIG_Python_GetSwigThis(result); \
    if (sobj && sobj->ptr == ((SwigPyObject *)a)->ptr) { \
      SWIG_Py_DECREF(result); \
      SWIG_Py_INCREF(a); \
      return a; \
    } \
  } \
  return result; \
}

typedef ternaryfunc ternarycallfunc;

#define SWIGPY_TERNARYFUNC_CLOSURE(wrapper)				\
SWIGINTERN PyObject *							\
wrapper##_ternaryfunc_closure(PyObject *a, PyObject *b, PyObject *c) {	\
  return SwigPyBuiltin_ternaryfunc_closure(wrapper, a, b, c);		\
}
SWIGINTERN PyObject *
SwigPyBuiltin_ternaryfunc_closure(SwigPyWrapperFunction wrapper, PyObject *a, PyObject *b, PyObject *c) {
  PyObject *tuple, *result;
  tuple = PyTuple_New(2);
  assert(tuple);
  SWIG_Py_INCREF(b);
  PyTuple_SET_ITEM(tuple, 0, b);
  if (c) {
    SWIG_Py_INCREF(c);
    PyTuple_SET_ITEM(tuple, 1, c);
  }
  result = wrapper(a, tuple);
  SWIG_Py_DECREF(tuple);
  return result;
}

#define SWIGPY_TERNARYCALLFUNC_CLOSURE(wrapper)					\
SWIGINTERN PyObject *								\
wrapper##_ternarycallfunc_closure(PyObject *a, PyObject *b, PyObject *c) {	\
  return SwigPyBuiltin_ternarycallfunc_closure(wrapper, a, b, c);		\
}
SWIGINTERN PyObject *
SwigPyBuiltin_ternarycallfunc_closure(SwigPyWrapperFunction wrapper, PyObject *a, PyObject *b, PyObject *c) {
  (void) c;
  return wrapper(a, b);
}

#define SWIGPY_LENFUNC_CLOSURE(wrapper)			\
SWIGINTERN Py_ssize_t					\
wrapper##_lenfunc_closure(PyObject *a) {		\
  return SwigPyBuiltin_lenfunc_closure(wrapper, a);	\
}
SWIGINTERN Py_ssize_t
SwigPyBuiltin_lenfunc_closure(SwigPyWrapperFunction wrapper, PyObject *a) {
  PyObject *resultobj;
  Py_ssize_t result;
  resultobj = wrapper(a, NULL);
  result = PyNumber_AsSsize_t(resultobj, NULL);
  SWIG_Py_DECREF(resultobj);
  return result;
}

#define SWIGPY_SSIZESSIZEARGFUNC_CLOSURE(wrapper)				\
SWIGINTERN PyObject *								\
wrapper##_ssizessizeargfunc_closure(PyObject *a, Py_ssize_t b, Py_ssize_t c) {	\
  return SwigPyBuiltin_ssizessizeargfunc_closure(wrapper, a, b, c);		\
}
SWIGINTERN PyObject *
SwigPyBuiltin_ssizessizeargfunc_closure(SwigPyWrapperFunction wrapper, PyObject *a, Py_ssize_t b, Py_ssize_t c) {
  PyObject *tuple, *result;
  tuple = PyTuple_New(2);
  assert(tuple);
  PyTuple_SET_ITEM(tuple, 0, PyLong_FromSsize_t(b));
  PyTuple_SET_ITEM(tuple, 1, PyLong_FromSsize_t(c));
  result = wrapper(a, tuple);
  SWIG_Py_DECREF(tuple);
  return result;
}

#define SWIGPY_SSIZESSIZEOBJARGPROC_CLOSURE(wrapper)						\
SWIGINTERN int											\
wrapper##_ssizessizeobjargproc_closure(PyObject *a, Py_ssize_t b, Py_ssize_t c, PyObject *d) {	\
  return SwigPyBuiltin_ssizessizeobjargproc_closure(wrapper, a, b, c, d);			\
}
SWIGINTERN int
SwigPyBuiltin_ssizessizeobjargproc_closure(SwigPyWrapperFunction wrapper, PyObject *a, Py_ssize_t b, Py_ssize_t c, PyObject *d) {
  PyObject *tuple, *resultobj;
  int result;
  tuple = PyTuple_New(d ? 3 : 2);
  assert(tuple);
  PyTuple_SET_ITEM(tuple, 0, PyLong_FromSsize_t(b));
  PyTuple_SET_ITEM(tuple, 1, PyLong_FromSsize_t(c));
  if (d) {
    SWIG_Py_INCREF(d);
    PyTuple_SET_ITEM(tuple, 2, d);
  }
  resultobj = wrapper(a, tuple);
  result = resultobj ? 0 : -1;
  SWIG_Py_DECREF(tuple);
  SWIG_Py_XDECREF(resultobj);
  return result;
}

#define SWIGPY_SSIZEARGFUNC_CLOSURE(wrapper)				\
SWIGINTERN PyObject *							\
wrapper##_ssizeargfunc_closure(PyObject *a, Py_ssize_t b) {		\
  return SwigPyBuiltin_funpack_ssizeargfunc_closure(wrapper, a, b);	\
}
SWIGINTERN PyObject *
SwigPyBuiltin_funpack_ssizeargfunc_closure(SwigPyWrapperFunction wrapper, PyObject *a, Py_ssize_t b) {
  PyObject *tuple, *result;
  tuple = PyTuple_New(1);
  assert(tuple);
  PyTuple_SET_ITEM(tuple, 0, PyLong_FromSsize_t(b));
  result = wrapper(a, tuple);
  SWIG_Py_DECREF(tuple);
  return result;
}

#define SWIGPY_FUNPACK_SSIZEARGFUNC_CLOSURE(wrapper)			\
SWIGINTERN PyObject *							\
wrapper##_ssizeargfunc_closure(PyObject *a, Py_ssize_t b) {		\
  return SwigPyBuiltin_ssizeargfunc_closure(wrapper, a, b);		\
}
SWIGINTERN PyObject *
SwigPyBuiltin_ssizeargfunc_closure(SwigPyWrapperFunction wrapper, PyObject *a, Py_ssize_t b) {
  PyObject *arg, *result;
  arg = PyLong_FromSsize_t(b);
  result = wrapper(a, arg);
  SWIG_Py_DECREF(arg);
  return result;
}

#define SWIGPY_SSIZEOBJARGPROC_CLOSURE(wrapper)					\
SWIGINTERN int									\
wrapper##_ssizeobjargproc_closure(PyObject *a, Py_ssize_t b, PyObject *c) {	\
  return SwigPyBuiltin_ssizeobjargproc_closure(wrapper, a, b, c);		\
}
SWIGINTERN int
SwigPyBuiltin_ssizeobjargproc_closure(SwigPyWrapperFunction wrapper, PyObject *a, Py_ssize_t b, PyObject *c) {
  PyObject *tuple, *resultobj;
  int result;
  tuple = PyTuple_New(2);
  assert(tuple);
  PyTuple_SET_ITEM(tuple, 0, PyLong_FromSsize_t(b));
  if (c) {
    SWIG_Py_INCREF(c);
    PyTuple_SET_ITEM(tuple, 1, c);
  }
  resultobj = wrapper(a, tuple);
  result = resultobj ? 0 : -1;
  SWIG_Py_XDECREF(resultobj);
  SWIG_Py_DECREF(tuple);
  return result;
}

#define SWIGPY_OBJOBJPROC_CLOSURE(wrapper)			\
SWIGINTERN int							\
wrapper##_objobjproc_closure(PyObject *a, PyObject *b) {	\
  return SwigPyBuiltin_objobjproc_closure(wrapper, a, b);	\
}
SWIGINTERN int
SwigPyBuiltin_objobjproc_closure(SwigPyWrapperFunction wrapper, PyObject *a, PyObject *b) {
  int result;
  PyObject *pyresult;
  PyObject *tuple;
  tuple = PyTuple_New(1);
  assert(tuple);
  SWIG_Py_INCREF(b);
  PyTuple_SET_ITEM(tuple, 0, b);
  pyresult = wrapper(a, tuple);
  result = pyresult ? (PyObject_IsTrue(pyresult) ? 1 : 0) : -1;
  SWIG_Py_XDECREF(pyresult);
  SWIG_Py_DECREF(tuple);
  return result;
}

#define SWIGPY_FUNPACK_OBJOBJPROC_CLOSURE(wrapper)			\
SWIGINTERN int								\
wrapper##_objobjproc_closure(PyObject *a, PyObject *b) {		\
  return SwigPyBuiltin_funpack_objobjproc_closure(wrapper, a, b);	\
}
SWIGINTERN int
SwigPyBuiltin_funpack_objobjproc_closure(SwigPyWrapperFunction wrapper, PyObject *a, PyObject *b) {
  int result;
  PyObject *pyresult;
  pyresult = wrapper(a, b);
  result = pyresult ? (PyObject_IsTrue(pyresult) ? 1 : 0) : -1;
  SWIG_Py_XDECREF(pyresult);
  return result;
}

#define SWIGPY_OBJOBJARGPROC_CLOSURE(wrapper)					\
SWIGINTERN int									\
wrapper##_objobjargproc_closure(PyObject *a, PyObject *b, PyObject *c) {	\
  return SwigPyBuiltin_objobjargproc_closure(wrapper, a, b, c);			\
}
SWIGINTERN int
SwigPyBuiltin_objobjargproc_closure(SwigPyWrapperFunction wrapper, PyObject *a, PyObject *b, PyObject *c) {
  PyObject *tuple, *resultobj;
  int result;
  tuple = PyTuple_New(c ? 2 : 1);
  assert(tuple);
  SWIG_Py_INCREF(b);
  PyTuple_SET_ITEM(tuple, 0, b);
  if (c) {
    SWIG_Py_INCREF(c);
    PyTuple_SET_ITEM(tuple, 1, c);
  }
  resultobj = wrapper(a, tuple);
  result = resultobj ? 0 : -1;
  SWIG_Py_XDECREF(resultobj);
  SWIG_Py_DECREF(tuple);
  return result;
}

#define SWIGPY_REPRFUNC_CLOSURE(wrapper)		\
SWIGINTERN PyObject *					\
wrapper##_reprfunc_closure(PyObject *a) {		\
  return SwigPyBuiltin_reprfunc_closure(wrapper, a);	\
}
SWIGINTERN PyObject *
SwigPyBuiltin_reprfunc_closure(SwigPyWrapperFunction wrapper, PyObject *a) {
  return wrapper(a, NULL);
}

#define SWIGPY_HASHFUNC_CLOSURE(wrapper)		\
SWIGINTERN Py_hash_t					\
wrapper##_hashfunc_closure(PyObject *a) {		\
  return SwigPyBuiltin_hashfunc_closure(wrapper, a);	\
}
SWIGINTERN Py_hash_t
SwigPyBuiltin_hashfunc_closure(SwigPyWrapperFunction wrapper, PyObject *a) {
  PyObject *pyresult;
  Py_hash_t result;
  pyresult = wrapper(a, NULL);
  if (!pyresult)
    return -1;
  result = SWIG_PyNumber_AsPyHash(pyresult);
  SWIG_Py_DECREF(pyresult);
  return result;
}

#define SWIGPY_ITERNEXTFUNC_CLOSURE(wrapper)		\
SWIGINTERN PyObject *					\
wrapper##_iternextfunc_closure(PyObject *a) {		\
  return SwigPyBuiltin_iternextfunc_closure(wrapper, a);\
}
SWIGINTERN PyObject *
SwigPyBuiltin_iternextfunc_closure(SwigPyWrapperFunction wrapper, PyObject *a) {
  return wrapper(a, NULL);
}

/* End of callback function macros for use in PyTypeObject */

#ifdef __cplusplus
}
#endif

