import director_protected_overloaded_import_a
import director_protected_overloaded_import_b
from swig_test_utils import swig_check

m = director_protected_overloaded_import_b.myPlugin()
swig_check(m.callSave1(1), 11)
swig_check(m.callSave2(1, 2), 103)

b = director_protected_overloaded_import_a.PluginBase()
swig_check(b.callSave1(3), 13)
swig_check(b.callSave2(3, 4), 107)


class MySub(director_protected_overloaded_import_b.myPlugin):
    def Save(self, *args):
        base_result = super().Save(*args)
        return base_result + 1000


s = MySub()
swig_check(s.callSave1(1), 1011)
swig_check(s.callSave2(1, 2), 1103)
