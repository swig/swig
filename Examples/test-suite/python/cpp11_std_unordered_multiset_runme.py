from cpp11_std_unordered_multiset import *

from swig_test_utils import swig_assert, swig_check, swig_get_annotations

swig_assert(sorted(identity_unordered_multiset((3, 1, 2, 2))) == [1, 2, 2, 3])

anno = swig_get_annotations(identity_unordered_multiset, "cpp11_std_unordered_multiset")
if anno:
    swig_check(anno, {"v": "collections.abc.Iterable[int]", "return": "typing.Tuple[int, ...]"})
