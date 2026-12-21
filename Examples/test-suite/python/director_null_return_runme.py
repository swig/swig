from director_null_return import *


class NoOverride(NullReturnBase):
    # get_pointer() is the C++ base class implementation, called via the director
    pass


class ReturnsNone(NullReturnBase):
    def get_pointer(self):
        return None


if not is_null_via_director(NullReturnBase()):
    raise RuntimeError("NullReturnBase.get_pointer() should return a null pointer")

for cls in (NoOverride, ReturnsNone):
    if not is_null_via_director(cls()):
        raise RuntimeError(cls.__name__ + ".get_pointer() should be seen as a null pointer by C++")
