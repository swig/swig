import sys
from swig_test_utils import swig_check
import python_multi_subinterpreter_a

# A module first imported into a sub-interpreter shares the types of the modules of the other interpreters, except with the limited API or before 3.8
shared = not python_multi_subinterpreter_a.limited_api() and sys.version_info >= (3, 8)

# Each legacy sub-interpreter imports python_multi_subinterpreter_b, which no other interpreter has imported, before python_multi_subinterpreter_a.
# Static -builtin types (SWIG_NO_HEAPTYPES) are made ready again in each interpreter, which loses their attributes.
if not python_multi_subinterpreter_a.static_builtin_types():
    code = """
import sys
sys.path[:] = {path!r}
import python_multi_subinterpreter_b as b
import python_multi_subinterpreter_a as a
s = a.make_sub(2)
if type(s) is not a.Sub:
    raise RuntimeError("make_sub() returned another class")
if {shared!r}:
    if b.sub_value(s) != 2:
        raise RuntimeError("sub_value() wrong")
    if type(b.make_sub_b(3)) is not a.Sub:
        raise RuntimeError("make_sub_b() returned another class")
""".format(path=sys.path, shared=shared)
    # Sub-interpreters one after the other, then one running another sub-interpreter while it uses the modules
    for i in range(3):
        swig_check(python_multi_subinterpreter_a.run_in_subinterpreter(code), 0)
    # Without interpreter ids the interpreters share the classes, so the nested sub-interpreter replaces those of the other one
    nested = code + """
if a.run_in_subinterpreter({code!r}) != 0:
    raise RuntimeError("nested sub-interpreter failed")
if {ids!r} and (type(s) is not a.Sub or type(a.make_sub(4)) is not a.Sub):
    raise RuntimeError("class of the other sub-interpreter used")
if {shared!r} and type(b.make_sub_b(5)) is not a.Sub:
    raise RuntimeError("make_sub_b() returned the class of the other sub-interpreter")
""".format(code=code, shared=shared, ids=python_multi_subinterpreter_a.interpreter_ids())
    swig_check(python_multi_subinterpreter_a.run_in_subinterpreter(nested), 0)
    # This interpreter imports python_multi_subinterpreter_c, whose Other type is that of python_multi_subinterpreter_b, while a sub-interpreter whose first module is python_multi_subinterpreter_b exists; its end must keep the class of Other here
    swig_check(python_multi_subinterpreter_a.run_in_subinterpreter(code, "import python_multi_subinterpreter_c"), 0)
    import python_multi_subinterpreter_c
    swig_check(type(python_multi_subinterpreter_c.make_other(9)) is python_multi_subinterpreter_c.Other, True)

# This interpreter imports python_multi_subinterpreter_b after the sub-interpreters that imported it have ended
import python_multi_subinterpreter_b
if python_multi_subinterpreter_a.interpreter_ids():
    swig_check(type(python_multi_subinterpreter_a.make_sub(6)) is python_multi_subinterpreter_a.Sub, True)
if shared:
    swig_check(python_multi_subinterpreter_b.sub_value(python_multi_subinterpreter_a.make_sub(7)), 7)
    swig_check(type(python_multi_subinterpreter_b.make_sub_b(8)) is python_multi_subinterpreter_a.Sub, True)
