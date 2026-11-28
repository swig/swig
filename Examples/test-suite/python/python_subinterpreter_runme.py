import sys
from swig_test_utils import swig_check
import python_subinterpreter

s = python_subinterpreter.Sub(1)
swig_check(python_subinterpreter.module_visible(), True)

# A legacy sub-interpreter importing the module while this interpreter uses it finds the types, the first type query included.
# concurrent.interpreters, new in 3.14, only creates isolated interpreters, which refuse SWIG modules, so the _interpreters
# module it is built on creates the legacy one. Static -builtin types (SWIG_NO_HEAPTYPES) are made ready again in each
# interpreter, which loses their attributes.
if sys.version_info >= (3, 14) and not python_subinterpreter.static_builtin_types():
    import _interpreters
    code = """
import sys
sys.path[:] = {path!r}
import python_subinterpreter
if not python_subinterpreter.module_visible():
    raise RuntimeError("module information not found")
if not python_subinterpreter.type_query("Sub *"):
    raise RuntimeError("type Sub * not found")
if python_subinterpreter.Sub(2).v != 2:
    raise RuntimeError("Sub(2).v wrong")
""".format(path=sys.path)
    interp = _interpreters.create("legacy")
    try:
        exc = _interpreters.run_string(interp, code)
    finally:
        _interpreters.destroy(interp)
    if exc is not None:
        raise RuntimeError("sub-interpreter failed: {}".format(exc.formatted))

swig_check(s.v, 1)
swig_check(python_subinterpreter.type_query("Sub *"), True)
