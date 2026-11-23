from overload_kwargs_partial import pkfoo
from swig_test_utils import *

# Positional dispatch still works for both overloads.
swig_assert(pkfoo(3) == 3)
swig_assert(pkfoo(1, 2) == 3)

# Keyword arguments are not supported when only some overloads enable them.
with swig_assert_raises(TypeError):
    pkfoo(x=3)
