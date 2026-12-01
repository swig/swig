import sys
from swig_test_utils import swig_check
import python_subinterpreter

s = python_subinterpreter.Sub(1)
swig_check(python_subinterpreter.module_visible(), True)

# A legacy sub-interpreter importing the module while this interpreter uses it finds the types, the first type query included, and has its own classes.
# Static -builtin types (SWIG_NO_HEAPTYPES) are made ready again in each interpreter, which loses their attributes.
if not python_subinterpreter.static_builtin_types():
    code = """
import sys
sys.path[:] = {path!r}
import python_subinterpreter
if not python_subinterpreter.module_visible():
    raise RuntimeError("module information not found")
if not python_subinterpreter.type_query("Sub *"):
    raise RuntimeError("type Sub * not found")
if type(python_subinterpreter.make_sub(2)) is not python_subinterpreter.Sub:
    raise RuntimeError("make_sub() returned another class")
if python_subinterpreter.Sub(2).v != 2:
    raise RuntimeError("Sub(2).v wrong")
""".format(path=sys.path)
    for i in range(2):
        swig_check(python_subinterpreter.run_in_subinterpreter(code), 0)
    # Sub-interpreters not importing the module, ending with objects of the module still alive and running another sub-interpreter
    swig_check(python_subinterpreter.run_in_subinterpreter("pass"), 0)
    swig_check(python_subinterpreter.run_in_subinterpreter(code + "kept = [python_subinterpreter.Sub(i) for i in range(3)]\n"), 0)
    # Objects held by a module global or by a class attribute, which a -builtin class cannot have, are freed when the sub-interpreter ends
    if python_subinterpreter.interpreter_ids():
        live = python_subinterpreter.live_counted()
        keep = "python_subinterpreter.kept = python_subinterpreter.Counted()\n"
        if not python_subinterpreter.is_python_builtin():
            keep += "python_subinterpreter.Counted.kept = python_subinterpreter.Counted()\n"
        swig_check(python_subinterpreter.run_in_subinterpreter(code + keep), 0)
        swig_check(python_subinterpreter.live_counted(), live)
    # Without interpreter ids the interpreters share the classes, so the nested sub-interpreter replaces those of the other one
    nested = code + """
kept = python_subinterpreter.Sub(3)
if python_subinterpreter.run_in_subinterpreter({code!r}) != 0:
    raise RuntimeError("nested sub-interpreter failed")
if {ids!r} and (type(kept) is not python_subinterpreter.Sub or type(python_subinterpreter.make_sub(4)) is not python_subinterpreter.Sub):
    raise RuntimeError("class of the other sub-interpreter used")
""".format(code=code, ids=python_subinterpreter.interpreter_ids())
    swig_check(python_subinterpreter.run_in_subinterpreter(nested), 0)
    # This interpreter keeps its own class, unless the interpreters cannot be told apart, and its global variables
    if python_subinterpreter.interpreter_ids():
        swig_check(type(python_subinterpreter.make_sub(3)) is python_subinterpreter.Sub, True)
    swig_check(str(python_subinterpreter.cvar), "(global_var)")

swig_check(s.v, 1)
swig_check(python_subinterpreter.type_query("Sub *"), True)
