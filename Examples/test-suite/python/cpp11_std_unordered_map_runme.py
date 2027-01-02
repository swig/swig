from cpp11_std_unordered_map import *

from swig_test_utils import swig_assert, swig_check, swig_get_annotations

swig_assert(inout({"a": 1})["a"] == 1)

anno = swig_get_annotations(inout, "cpp11_std_unordered_map")
if anno:
    swig_check(anno, {"m": "typing.Dict[str, int]", "return": "UnorderedMapStringInt"})
