from cpp11_std_unordered_set import *

from swig_test_utils import swig_assert, swig_check, swig_get_annotations

swig_assert(sorted(identity_unordered_set((3, 1, 2))) == [1, 2, 3])

anno = swig_get_annotations(identity_unordered_set, "cpp11_std_unordered_set")
if anno:
    swig_check(anno, {"v": "collections.abc.Iterable[int]", "return": "typing.Tuple[int, ...]"})
