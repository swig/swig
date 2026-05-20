from li_std_tuple import *

from swig_test_utils import swig_get_annotations

def check(flag):
    if not flag:
        raise RuntimeError("Check failed")

# Test by-value parameter with Python tuple input
r = sum_pair_values((3, 4.5))
check(r == 7.5)

# Test return value (should be a Python tuple)
r2 = make_int_double(10, 20.5)
check(isinstance(r2, tuple))
check(r2[0] == 10)
check(r2[1] == 20.5)

# Test both by-val and by-const-ref parameters
r3 = pass_tuples((1, 2.5), (10, 20.0))
check(isinstance(r3, tuple))
check(r3[0] == 11)
check(r3[1] == 22.5)

# PEP 484 annotations are only generated with -typehints (or in a -pyi stub):
# a std::tuple is annotated as a tuple of any elements, on input and output
for func, expected in [
    (sum_pair_values, {"t": "typing.Tuple[typing.Any, ...]", "return": "float"}),
    (make_int_double, {"a": "int", "b": "float", "return": "typing.Tuple[typing.Any, ...]"}),
    (pass_tuples, {"by_val": "typing.Tuple[typing.Any, ...]",
                   "by_const_ref": "typing.Tuple[typing.Any, ...]",
                   "return": "typing.Tuple[typing.Any, ...]"}),
]:
    anno = swig_get_annotations(func, "li_std_tuple")
    if anno:
        check(anno == expected)
