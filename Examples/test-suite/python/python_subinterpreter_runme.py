import subprocess
import sys
from swig_test_utils import swig_check
import python_subinterpreter

s = python_subinterpreter.Sub(1)
swig_check(python_subinterpreter.module_visible(), True)
python_subinterpreter.remember_this_and_type_cache()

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
if python_subinterpreter.interpreter_ids() and not python_subinterpreter.own_this_and_type_cache():
    raise RuntimeError("the 'this' string or the type query cache of another interpreter used")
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
        # A __del__ method run as the sub-interpreter ends, after its runtime data is destroyed, can make a -builtin object
        if python_subinterpreter.is_python_builtin():
            create = "class Create:\n    def __init__(self):\n        self.cls = python_subinterpreter.Counted\n    def __del__(self):\n        self.cls()\ncreate = Create()\n"
            swig_check(python_subinterpreter.run_in_subinterpreter(code + create), 0)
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
swig_check(python_subinterpreter.own_this_and_type_cache(), False)

# Python ended and initialized again, as an application embedding Python can do, in another process as Python cannot end in this one
# Not on Windows, which calls the atexit() functions of a DLL while it unloads the DLL
if python_subinterpreter.heap_types() and sys.platform != "win32":
    reinit = """
import sys
sys.path[:] = {path!r}
import python_subinterpreter
if not python_subinterpreter.Sub(2).thisown:
    raise RuntimeError("Sub(2).thisown wrong")
live = python_subinterpreter.live_counted()
python_subinterpreter.Counted()
if python_subinterpreter.live_counted() != live:
    raise RuntimeError("Counted not deleted")
if type(python_subinterpreter.get_base()) is not python_subinterpreter.Base:
    raise RuntimeError("get_base() returned another class")
python_subinterpreter.get_hidden()
""".format(path=sys.path)
    child = """
import sys
sys.path[:] = {path!r}
import python_subinterpreter
# A reference never released on purpose, as C code keeping an object can do, so the object outlives Python
python_subinterpreter.leak_reference(python_subinterpreter.Sub(1).this)
python_subinterpreter.reinitialize_and_exit({reinit!r})
""".format(path=sys.path, reinit=reinit)
    swig_check(subprocess.call([sys.executable, "-c", child]), 0)
