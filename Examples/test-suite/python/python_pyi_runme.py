import ast
import sys

from swig_test_utils import swig_stub_is_overload

import python_pyi
from swig_test_utils import swig_assert, swig_assert_raises, swig_check

w = python_pyi.Widget(42)
if w.getId() != 42:
    raise RuntimeError("Widget.getId() returned the wrong value")
if python_pyi.Widget.create(7).getId() != 7:
    raise RuntimeError("Widget.create() returned the wrong value")
if python_pyi.OverloadedWidget.create(7).getId() != 7:
    raise RuntimeError("OverloadedWidget.create() returned the wrong value")
if python_pyi.OverloadedWidget.create(7, 3).getId() != 10:
    raise RuntimeError("OverloadedWidget.create() returned the wrong value for the second overload")

swig_check(python_pyi.overloaded(), 42)
swig_check(python_pyi.overloaded(1), 2)
swig_check(python_pyi.overloaded(1, 2), 3)
swig_check(python_pyi.not_overloaded(1, 2), 3)
swig_check(python_pyi.widest("text"), 1)
swig_check(python_pyi.widest(python_pyi.Widget(1)), 2)
swig_check(python_pyi.widest(5), 3)
with swig_assert_raises(TypeError):
    python_pyi.overloaded(a=1)

m = python_pyi.Members(42)
swig_check(m.readonly_value, 43)
swig_check(m.constant_value, 44)
swig_check(m.untyped_value, 7)
for name in ("readonly_value", "constant_value", "untyped_value"):
    with swig_assert_raises(AttributeError):
        setattr(m, name, 0)
m.writable = 5
swig_check(m.writable, 5)

swig_check(python_pyi.stub_hidden(3), 4)
swig_check(python_pyi.stub_replaced(3), 6)
swig_check(python_pyi.stub_visible(3), 3)
sw = python_pyi.StubWidget(5)
swig_check(sw.call(2), 7)
swig_check(sw.call(2, 3), 10)
swig_check(python_pyi.StubWidget.twice(4), 8)
swig_check(sw.ordinary(9), 9)
swig_check(sw.internal(2), 3)

with open("python_pyi.pyi") as f:
    source = f.read()

# Must always be syntactically valid Python.
tree = ast.parse(source, filename="python_pyi.pyi")

names = set()
for node in ast.walk(tree):
    if isinstance(node, (ast.FunctionDef, ast.ClassDef)):
        names.add(node.name)
    elif isinstance(node, ast.AnnAssign) and isinstance(node.target, ast.Name):
        names.add(node.target.id)

# Everything expected from a -builtin class should appear in the stub.
expected = {"Empty", "SizedCollection", "Widget", "__init__", "getId", "create", "id", "make_unwrapped", "SWIGTYPE_p_Unwrapped"}
missing = expected - names
if missing:
    raise RuntimeError("python_pyi.pyi is missing expected declarations: %s" % sorted(missing))

# An overloaded method is declared with **kwargs as well as *args, so that it stays assignable to the one it hides.
for node in ast.walk(tree):
    if isinstance(node, ast.ClassDef) and node.name == "OverloadedWidget":
        for method in node.body:
            if isinstance(method, ast.FunctionDef) and method.name == "create":
                if swig_stub_is_overload(method):
                    if method.args.kwarg is not None or method.args.vararg is not None:
                        raise RuntimeError(
                            "Overloads for OverloadedWidget.create should not use *args or **kwargs"
                        )
                elif method.args.kwarg is None:
                    raise RuntimeError(
                        "python_pyi.pyi should declare OverloadedWidget.create with **kwargs"
                    )

# Overload declarations are positional-only, as the dispatcher does not accept keyword arguments.
# The test-suite turns the parameter markers off with python:annotations:nomarkers before Python 3.8.
def positional_only(name):
    nodes = [node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == name]
    return [[arg.arg for arg in getattr(node.args, "posonlyargs", [])] for node in nodes]

posonly = sys.version_info >= (3, 8)
swig_check(positional_only("overloaded"), [[], ["a"], ["a", "b"]] if posonly else [[], [], []])
# The functions of -builtin and -fastproxy are the C functions, which do not accept keyword arguments either
c_functions = posonly and (python_pyi.is_python_builtin() or python_pyi.is_python_fastproxy())
swig_check(positional_only("not_overloaded"), [["a", "b"]] if c_functions else [[]])
widget = next(node for node in tree.body if isinstance(node, ast.ClassDef) and node.name == "Widget")
methods = {node.name: [arg.arg for arg in getattr(node.args, "posonlyargs", [])] for node in widget.body if isinstance(node, ast.FunctionDef)}
swig_check(methods["create"], ["id"] if c_functions else [])
swig_check(methods["getId"], [])
# -fastproxy keeps __init__ as a function in the .py file
swig_check(methods["__init__"], ["self", "id"] if posonly and python_pyi.is_python_builtin() else [])
swig_check(positional_only("overloaded_nomarkers"), [[], []])

def declared(name):
    nodes = [node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == name]
    return [[arg.arg for arg in getattr(node.args, "posonlyargs", []) + node.args.args] + (["*" + node.args.vararg.arg] if node.args.vararg else []) for node in nodes]

swig_check(declared("widest"), [["number"], ["w"], ["*args"]])
swig_check(declared("renamed_parameters"), [["a"]] if posonly else [["a"], ["b"]])

# Overloads hiding a base class method have no parameter marker, to stay assignable to the base class method
overloaded_widget = next(node for node in tree.body if isinstance(node, ast.ClassDef) and node.name == "OverloadedWidget")
for method in overloaded_widget.body:
    if isinstance(method, ast.FunctionDef) and method.name == "create":
        swig_check(getattr(method.args, "posonlyargs", []), [])
private_widget = next(node for node in tree.body if isinstance(node, ast.ClassDef) and node.name == "PrivateWidget")
for method in private_widget.body:
    if isinstance(method, ast.FunctionDef) and method.name == "create":
        swig_check(len(getattr(method.args, "posonlyargs", [])) > 0, posonly)

# Read only members are properties without a setter, annotated with the 'out' type; writable members keep the input type.
members = next(node for node in tree.body if isinstance(node, ast.ClassDef) and node.name == "Members")
for name in ("readonly_value", "constant_value"):
    prop = next(node for node in members.body if isinstance(node, ast.FunctionDef) and node.name == name)
    swig_check([decorator.id for decorator in prop.decorator_list], ["property"])
    swig_check(ast.literal_eval(prop.returns), "int")
    swig_assert(not any(isinstance(node, ast.AnnAssign) and node.target.id == name for node in members.body))
prop = next(node for node in members.body if isinstance(node, ast.FunctionDef) and node.name == "readonly_value")
swig_check(ast.get_docstring(prop), "A read only value.")
writable = next(node for node in members.body if isinstance(node, ast.AnnAssign) and node.target.id == "writable")
swig_check(ast.literal_eval(writable.annotation), "typing.Union[int, float]")
prop = next(node for node in members.body if isinstance(node, ast.FunctionDef) and node.name == "untyped_value")
swig_check([decorator.id for decorator in prop.decorator_list], ["property"])
swig_check(prop.returns.value.id, "typing")
swig_check(prop.returns.attr, "Any")

# python:stub declarations replace the generated ones, an empty one leaves it out and a cleared one keeps it.
functions = {node.name: node for node in tree.body if isinstance(node, ast.FunctionDef)}
swig_assert("stub_hidden" not in functions, "python:stub with an empty value did not leave the function out")
swig_check([arg.arg for arg in functions["stub_replaced"].args.args], ["value"])
swig_check(ast.literal_eval(functions["stub_visible"].returns), "int")
stub_widget = next(node for node in tree.body if isinstance(node, ast.ClassDef) and node.name == "StubWidget")
methods = [node.name for node in stub_widget.body if isinstance(node, ast.FunctionDef)]
swig_check([methods.count(name) for name in ("__init__", "call", "ordinary", "twice", "internal")], [1, 1, 1, 1, 0])
method = next(node for node in stub_widget.body if isinstance(node, ast.FunctionDef) and node.name == "call")
swig_check([arg.arg for arg in method.args.args], ["self", "value", "extra"])
method = next(node for node in stub_widget.body if isinstance(node, ast.FunctionDef) and node.name == "twice")
swig_check([d.id for d in method.decorator_list], ["staticmethod"])

# The opaque type wrapper class is only ever generated into the .pyi file.
classes = {node.name for node in ast.walk(tree) if isinstance(node, ast.ClassDef)}
if "SWIGTYPE_p_Unwrapped" not in classes:
    raise RuntimeError("python_pyi.pyi should declare the SWIGTYPE_p_Unwrapped class")

# The import attribute of python:abc added the import needed by the collections.abc base class.
swig_check(source.count("\nimport collections.abc\n"), 1)

# %pythonstubcode inserted its code in the stub only.
swig_assert("\nSTUB_ONLY: int\n" in source, "python_pyi.pyi is missing the %pythonstubcode code")
with open("python_pyi.py") as f:
    swig_assert("STUB_ONLY" not in f.read(), "python_pyi.py should not have the %pythonstubcode code")

# %pythonstubbegin inserted its code at the top of the stub, before any real code.
marker = "# Generated by %pythonstubbegin"
if marker not in source:
    raise RuntimeError("python_pyi.pyi is missing the %pythonstubbegin code")
if source.index(marker) > source.index("import typing"):
    raise RuntimeError("python_pyi.pyi has the %pythonstubbegin code after the import typing statement")

# TYPE_CHECKING is meaningless in a .pyi (it is never executed, only read by
# a type checker), so SWIGTYPE_p_Unwrapped must not be guarded by it there.
if "TYPE_CHECKING" in source:
    raise RuntimeError("python_pyi.pyi should not guard anything with typing.TYPE_CHECKING")

# The low-level module stub declares everything the module exports, so it must not be marked incomplete.
with open("_python_pyi.pyi") as f:
    lowlevel_source = f.read()
if "__getattr__" in lowlevel_source:
    raise RuntimeError("_python_pyi.pyi should declare every export instead of a catch-all __getattr__")
# python:stub only applies to the high-level stub.
lowlevel = ast.parse(lowlevel_source)
swig_assert(any(isinstance(node, ast.FunctionDef) and node.name == "stub_hidden" for node in lowlevel.body), "Low-level exports must remain declared")

with open("python_pyi.py") as f:
    py_source = f.read()
py_tree = ast.parse(py_source, filename="python_pyi.py")

# The .py file keeps just the guarded 'this' declaration, which __disown__ needs to type check.
# There are no proxy classes at all to declare it in when -builtin is used.
py_classes = [node for node in ast.walk(py_tree) if isinstance(node, ast.ClassDef)]
if py_classes and "if typing.TYPE_CHECKING:" not in py_source:
    raise RuntimeError("python_pyi.py should declare 'this' guarded by typing.TYPE_CHECKING")
for node in ast.walk(py_tree):
    if isinstance(node, ast.AnnAssign) and getattr(node.target, "id", None) != "this":
        raise RuntimeError("python_pyi.py should have no variable annotations except 'this' when -pyi is used")
    # _swig_dispatch is type checker plumbing for the overload dispatchers in this file, not an annotation of the wrapped API.
    if isinstance(node, ast.FunctionDef) and node.name != "_swig_dispatch" and (node.returns is not None or any(a.annotation is not None for a in node.args.args)):
        raise RuntimeError("python_pyi.py should have no function annotations when -pyi is used")

# The type wrapper classes only exist to give an annotation a name, and the annotations are in the stub.
if "SWIGTYPE_p_Unwrapped" in py_source:
    raise RuntimeError("python_pyi.py should not declare SWIGTYPE_p_Unwrapped when -pyi is used")
