from python_threads import *
from swig_test_utils import swig_assert_raises, swig_check

action = ActionGroup()
count = 1
for child in action.GetActionList():
    if child.val != count:
        raise RuntimeError(
            "Expected: " + str(count) + " got: " + str(child.val))
    count = count + 1

# Was seg faulting at the end here

# Slicing uses the Python C API, so must take the GIL
v = VectorInt([1000, 2000, 3000])
swig_check(list(v[2**70:]), [])
v[2**70:] = [4000]
del v[-2**70:1]
swig_check(list(v), [2000, 3000, 4000])
with swig_assert_raises(TypeError):
    v["a":]

# Iterator value() makes a Python object, so must take the GIL (values above 256 are not cached ints)
swig_check(v.iterator().value(), 2000)
