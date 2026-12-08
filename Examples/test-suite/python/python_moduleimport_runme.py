import sys
from swig_test_utils import swig_assert_raises

# A constant whose value cannot be made fails the import with that error, and importing again then works
sys.python_moduleimport_fail = True
with swig_assert_raises(ValueError):
    import python_moduleimport
del sys.python_moduleimport_fail

import python_moduleimport

if python_moduleimport.CHECKED_CONSTANT != 1:
    raise RuntimeError("CHECKED_CONSTANT")

# Test custom moduleimport in %module
if python_moduleimport.simple_function(99) != 99:
    raise RuntimeError("simple_function")

if python_moduleimport.extra_import_variable != "custom import of _python_moduleimport":
    raise RuntimeError("custom import")


# Test the swig runtime module contains the expected names/types
import importlib
swig_runtime_version = python_moduleimport.runtime_version()
swig_runtime_data = importlib.import_module("swig_runtime_data" + swig_runtime_version) # Equivalent to (for version 6): import swig_runtime_data6 as swig_runtime_data

names = dir(swig_runtime_data)
expected_names = ("SwigPyObject", "SwigPyPacked", "SwigVarLink")
for name in expected_names:
    if name not in names:
        raise RuntimeError("{} not in {}".format(name, names))

cvar_type = type(python_moduleimport.cvar)
if cvar_type.__name__ != "SwigVarLink":
    raise RuntimeError("cvar type name is incorrect: {}".format(cvar_type.__name__))
