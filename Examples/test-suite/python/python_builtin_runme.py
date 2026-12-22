import gc
import sys
import weakref
from python_builtin import *
from swig_test_utils import swig_assert, swig_assert_raises, swig_check

if is_python_builtin():
  # Test 0 for default tp_hash
  vs = ValueStruct(1234)
  h = hash(vs)
  d = dict()
  d[h] = "hi"
  if h not in d:
    raise RuntimeError("h should be in d")
  h2 = hash(ValueStruct.inout(vs))
  if h != h2:
    raise RuntimeError("default tp_hash not working")

  # Test 1a for tp_hash
  if hash(SimpleValue(222)) != 222:
    raise RuntimeError("tp_hash not working")

  # Test 1b for tp_hash
  if hash(SimpleValue2(333)) != 333:
    raise RuntimeError("tp_hash not working")

  # Test 2 for tp_hash
  try:
    # Was incorrectly raising: SystemError: error return without exception set
    h = hash(BadHashFunctionReturnType())
    raise RuntimeError("Missing TypeError")
  except TypeError:
    pass

  # Test 3 for tp_hash
  passed = False
  try:
    h = hash(ExceptionHashFunction())
  except RuntimeError as e:
    passed = str(e).find("oops") != -1
    pass

  if not passed:
    raise RuntimeError("did not catch exception in hash()")

  # Test 4 for tp_dealloc (which is handled differently to other slots in the SWIG source)
  runtime = [m for n, m in sys.modules.items() if n.startswith("swig_runtime_data")][0]
  capsule = getattr(runtime, [a for a in dir(runtime) if a.startswith("interpreter_capsule")][0])
  capsule_refs = sys.getrefcount(capsule)
  d = Dealloc1()
  if cvar.Dealloc1CalledCount != 0:
    raise RuntimeError("count should be 0")
  del d
  if cvar.Dealloc1CalledCount != 1:
    raise RuntimeError("count should be 1")

  d = Dealloc2()
  if cvar.Dealloc2CalledCount != 0:
    raise RuntimeError("count should be 0")
  del d
  if cvar.Dealloc2CalledCount != 1:
    raise RuntimeError("count should be 1")

  d = Dealloc3()
  if cvar.Dealloc3CalledCount != 0:
    raise RuntimeError("count should be 0")
  del d
  if cvar.Dealloc3CalledCount != 1:
    raise RuntimeError("count should be 1")

  d = Dealloc4()
  del d
  swig_check(cvar.Dealloc4CalledCount, 1)

  # The garbage collector does not track the object a tp_dealloc function given by the user frees, so it does not free it again
  gc.collect()
  swig_check((cvar.Dealloc1CalledCount, cvar.Dealloc2CalledCount, cvar.Dealloc3CalledCount, cvar.Dealloc4CalledCount), (1, 1, 1, 1))

  # A -builtin class instance takes no reference on the runtime data, also when given ownership, as a tp_dealloc function would not release it
  d = Dealloc1()
  d.thisown = 0
  d.thisown = 1
  del d

  if sys.getrefcount(capsule) != capsule_refs:
    raise RuntimeError("a -builtin class instance kept a reference on the runtime data")

  # Test 5 for python:compare feature
  m10 = MyClass(10)
  m20 = MyClass(20)
  m15 = MyClass(15)

  if not m10 < m15:
    raise RuntimeError("m10 < m15")
  if not m10 < m20:
    raise RuntimeError("m10 < m20")
  if not m15 < m20:
    raise RuntimeError("m15 < m20")

  if m10 > m15:
    raise RuntimeError("m10 > m15")
  if m10 > m20:
    raise RuntimeError("m10 > m20")
  if m15 > m20:
    raise RuntimeError("m15 > m20")

  if MyClass.less_than_counts != 6:
    raise RuntimeError("python:compare feature not working")

# Test 6
sa = SimpleArray(5)
elements = [x for x in sa]
if elements != [0, 10, 20, 30, 40]:
  raise RuntimeError("Iteration not working")
if len(sa) != 5:
  raise RuntimeError("len not working")
for i in range(5):
  if sa[i] != i*10:
    raise RuntimeError("indexing not working")
subslice = sa[1:3]
elements = [x for x in subslice]
if elements != [10, 20]:
  raise RuntimeError("slice not working")

# Test 7 mapping to Python's pow
x = ANumber(2)
y = ANumber(4)
z = x ** y
if z.Value() != 16:
  raise RuntimeError("x ** y wrong")
z = pow(x, y)
if z.Value() != 16:
  raise RuntimeError("pow(x, y) wrong")
z = ANumber(9)
z = pow(x, y, z)
if z.Value() != 7:
  raise RuntimeError("pow(x, y, z) wrong")

# Test 8 https://github.com/swig/swig/pull/2771 __setitem__ for deleting item, uses C NULL
def check_gsi(gsi, idx, value, args_count, kw_count):
  if gsi.idx != idx:
    raise RuntimeError("idx wrong {}".format(idx))
  if gsi.value != value:
    raise RuntimeError("value wrong {}".format(value))
  if gsi.args_count != args_count:
    raise RuntimeError("args_count wrong {}".format(args_count))
  if gsi.kw_count != kw_count:
    raise RuntimeError("kw_count wrong {}".format(kw_count))
  gsi.reset()

if is_python_builtin():
  gsi = GetSetItem()
  gsi[0] = 111
  check_gsi(gsi, 0, 111, -100, -100)
  del gsi[0]
  check_gsi(gsi, 0, -11, -100, -100)
  gsi(222, fred = 333, jack = 444)
  check_gsi(gsi, -100, -100, 1, 2)
  gsi(333)
  check_gsi(gsi, -100, -100, 1, -11)

# Test 9 wrappers chained by a second __init__() or by append() are freed with the first wrapper
c = Chained()
c.__init__()
del c
swig_check(cvar.ChainedDestroyedCount, 2)
c = Chained()
appended = Chained()
refs = sys.getrefcount(appended.this)
c.this.append(appended.this)
swig_check(sys.getrefcount(appended.this), refs + 1)
del c
swig_check(sys.getrefcount(appended.this), refs)
swig_check(cvar.ChainedDestroyedCount, 3)
del appended
swig_check(cvar.ChainedDestroyedCount, 4)
# A long chain is freed and shown by repr() without overflowing the C stack
cvar.ChainedDestroyedCount = 0
c = Chained()
long_chain_count = 200000
for i in range(long_chain_count):
  c.this.append(Chained().this)
swig_check(repr(c.this).count("Swig Object of type"), long_chain_count + 1)
del c
swig_check(cvar.ChainedDestroyedCount, long_chain_count + 1)
# Calling __init__() many times is not slowed down by the length of the chain
cvar.ChainedDestroyedCount = 0
c = Chained()
for i in range(long_chain_count):
  c.__init__()
del c
swig_check(cvar.ChainedDestroyedCount, long_chain_count + 1)
# The last object added to the chain is the one used, with and without -builtin
class ChainedValue(Chained, ValueStruct):
  def __init__(self):
    Chained.__init__(self)
    ValueStruct.__init__(self, 1)
    ValueStruct.__init__(self, 2)
cv = ChainedValue()
swig_check(ValueStruct.inout(cv).value, 2)

# Test 10 the garbage collector sees the reference a class holds on its heap metaclass
Py_TPFLAGS_HEAPTYPE = 1 << 9
if is_python_builtin() and sys.version_info >= (3, 9) and type(SimpleValue).__flags__ & Py_TPFLAGS_HEAPTYPE:
  swig_assert(SimpleValue in gc.get_referrers(type(SimpleValue)), "SimpleValue not found as referring to its metaclass")

# Test 11 the garbage collector sees the reference a static member variable descriptor holds on its heap type
if is_python_builtin() and sys.version_info >= (3, 9):
  static_var = MyClass.__dict__["less_than_counts"]
  if type(static_var).__flags__ & Py_TPFLAGS_HEAPTYPE:
    swig_assert(static_var in gc.get_referrers(type(static_var)), "less_than_counts descriptor not found as referring to its type")

# Test 12 an object of a class whose destructor is not public is freed and an owning object is reported as a memory leak
freed = []
npd = NoPublicDestructor.instance()
npd_ref = weakref.ref(npd, freed.append)
del npd
swig_check(len(freed), 1)
if sys.version_info >= (3, 8):
  unraisables = []
  def unraisable_hook(unraisable):
    unraisables.append((unraisable.exc_type, str(unraisable.exc_value), unraisable.object))
  default_unraisablehook = sys.unraisablehook
  sys.unraisablehook = unraisable_hook
  try:
    npd = NoPublicDestructor.instance()
    del npd
    swig_check(unraisables, [])
    npd = NoPublicDestructor.instance()
    npd.thisown = True
    del npd
  finally:
    sys.unraisablehook = default_unraisablehook
  reporter = "SwigPyBuiltin_BadDestructor" if is_python_builtin() else "SwigPyObject_dealloc"
  swig_check(unraisables, [(TypeError, "Swig detected a memory leak in type 'python_builtin.NoPublicDestructor': no callable destructor found.", reporter)])

# Test 13 a read only global variable added to the module is not leaked
if is_python_builtin():
  rogc_ref = weakref.ref(read_only_global_class)
  for module_name in ("_python_builtin", "python_builtin", __name__):
    delattr(sys.modules[module_name], "read_only_global_class")
  gc.collect()
  swig_check(rogc_ref(), None)

# Test 14 objects in a reference cycle through __dict__ are collected and an object is a referrer of its heap type (#3632)
class ChainedSub(Chained):
  pass


def make_chained():
  Chained()


def make_chained_self_cycle():
  obj = Chained()
  obj.attr = obj


def make_chained_pair_cycle():
  a, b = Chained(), Chained()
  a.attr, b.attr = b, a


def make_chained_returned_self_cycle():
  obj = Chained.make()
  obj.attr = obj


def make_chained_sub_class_cycle():
  class HeldSub(Chained):
    instances = []
  HeldSub.instances.append(HeldSub())


def make_chained_sub_self_cycle():
  obj = ChainedSub()
  obj.attr = obj


def make_chained_sub_pair_cycle():
  a, b = ChainedSub(), ChainedSub()
  a.attr, b.attr = b, a


for factory, expected in ((make_chained, 1),
                          (make_chained_self_cycle, 1),
                          (make_chained_pair_cycle, 2),
                          (make_chained_returned_self_cycle, 1),
                          (make_chained_sub_class_cycle, 1),
                          (make_chained_sub_self_cycle, 1),
                          (make_chained_sub_pair_cycle, 2)):
  before = cvar.ChainedDestroyedCount
  factory()
  gc.collect()
  swig_check(cvar.ChainedDestroyedCount - before, expected)

if is_python_builtin() and sys.version_info >= (3, 9):
  for obj in (Chained(), Chained.make(), ChainedSub()):
    if type(obj).__flags__ & Py_TPFLAGS_HEAPTYPE:
      swig_assert(obj in gc.get_referrers(type(obj)), "{} not found as referring to its type".format(obj))

# Runtime signatures, read by Python from the start of each docstring
if is_python_builtin():
  import inspect
  swig_check(str(inspect.signature(signature_function)), "(a, b=2, /)")
  swig_check(str(inspect.signature(signature_kwargs)), "(a, b=2)")
  swig_check(str(inspect.signature(signature_compact)), "(a, b=2, /)")
  # Python 3.9 and earlier drop the signature from the docstring of a heap type
  if sys.version_info >= (3, 10) or not SignatureClass.__flags__ & Py_TPFLAGS_HEAPTYPE:
    swig_check(str(inspect.signature(SignatureClass)), "(sides, /)")
  swig_check(str(inspect.signature(SignatureClass.area)), "(self, factor, /)")
  swig_check(str(inspect.signature(SignatureClass(3).area)), "(factor, /)")
  swig_check(str(inspect.signature(SignatureClass.twice)), "(x, /)")
  swig_check(signature_function.__doc__, None)
  with swig_assert_raises(ValueError):
    inspect.signature(signature_overloaded)
swig_check(signature_kwargs(a=1, b=3), 4)
swig_check(signature_compact(1), 3)
swig_check(SignatureClass(3).area(2), 6)
