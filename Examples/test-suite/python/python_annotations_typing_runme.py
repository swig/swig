from swig_test_utils import (
    swig_annotations_in_stub,
    swig_assert,
    swig_assert_raises,
    swig_check,
    swig_get_annotations,
    swig_get_overload_annotations,
    swig_can_get_overloads,
)

from python_annotations_typing import *
import sys
import typing

# Annotations are only added to the runtime objects for the default proxy classes,
# but with -pyi they are always available in the generated .pyi stub file
annotations_supported = swig_annotations_in_stub() or not(is_python_builtin() or is_python_fastproxy())


def get_annotations(obj):
    return swig_get_annotations(obj, "python_annotations_typing", is_python_fastproxy())

def check_overloads(fn, expected, implementation={"args": "typing.Any"}):
    if len(expected) > 0:
        if swig_annotations_in_stub():
            # Ensure that there's no declaration without @typing.overload.
            # mypy doesn't like that: "An implementation for an overloaded function is not allowed in a stub file".
            swig_check(get_annotations(fn), None)
        else:
            # There are some overloads, ensure that the actual function only has its catch all parameters annotated.
            swig_check(get_annotations(fn), implementation)

    # Without a stub file the declarations can only be read with Python 3.11 and later
    if not swig_can_get_overloads():
        return

    swig_check(
        swig_get_overload_annotations(
            fn, "python_annotations_typing", is_python_fastproxy()
        ),
        expected
    )


def overloads_without_def(source):
    """The names of the @typing.overload declarations in the Python source not followed by a def"""
    import ast
    missing = []
    bodies = [node.body for node in ast.walk(ast.parse(source)) if isinstance(node, (ast.Module, ast.ClassDef))]
    for body in bodies:
        defs = []
        for node in body:
            defs += node.body + node.orelse if isinstance(node, ast.If) else [node]
        defs = [node for node in defs if isinstance(node, ast.FunctionDef)]
        for i, node in enumerate(defs):
            is_overload = lambda n: any(isinstance(d, ast.Attribute) and d.attr == "overload" for d in n.decorator_list)
            if is_overload(node) and not any(n.name == node.name and not is_overload(n) for n in defs[i + 1:]):
                missing.append(node.name)
    return missing

swig_check(overloads_without_def("@typing.overload\ndef f(x: int) -> int: ...\n"), ["f"])
import python_annotations_typing
with open(python_annotations_typing.__file__) as f:
    swig_check(overloads_without_def(f.read()), [])

swig_check(overloaded_order(2), 4)
if not is_python_builtin():
    swig_check(Overloader.mixedStaticLast(Overloader(1), 3), 3)
    swig_check(Overloader.mixedStaticLast(3, 4), 7)
    swig_check(Overloader(1).mixedInstanceLast(3), 3)
swig_check(ShadowOverloads(5).value, 5)
if not is_python_builtin():
    swig_check(Overloader().withDefaults2(1), "first\n        second")
swig_check(make_renamed(3).value, 3)
swig_check(type(overloaded_order(2)), int)
swig_check(overloaded_merged(2), 2)
swig_check(type(overloaded_defaults(2)), int)
swig_check(compact_keywords(x=1, y=2), 3)
swig_check(Compact().scaled(), 6)
swig_check(Compact(4).scaled(3), 12)
swig_check(Compact.twice(), 2)
swig_check(compact_overloaded(1), 2)
swig_check(compact_overloaded("text"), "text")
swig_check(typemap_default(), 13)
swig_check(typemap_default(1), 1)

if annotations_supported:
    anno = get_annotations(global_ints)
    if anno != {
        "ri": "SWIGTYPE_p_int",
        "t": "TemplateShort",
        "return": "typing.Optional[SWIGTYPE_p_int]",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    swig_check(get_annotations(make_renamed), {"value": "int", "return": "typing.Optional[Renamed]"})

    # The declarations are in the order the dispatcher tries the overloads
    check_overloads(
        global_overloaded,
        [
            {"return": "typing.Optional[SWIGTYPE_p_int]"},
            {
                "ri": "SWIGTYPE_p_int",
                "return": "typing.Optional[SWIGTYPE_p_int]",
            },
        ],
    )

    check_overloads(
        overloaded_order,
        [
            {"x": "int", "return": "int"},
            {"x": "float", "return": "float"},
        ],
    )

    # The overload declarations are positional-only, as the dispatcher does not accept keyword arguments
    if not swig_annotations_in_stub() and swig_can_get_overloads() and sys.version_info >= (3, 8):
        import inspect
        for overload in typing.get_overloads(overloaded_order):
            kinds = [parameter.kind for parameter in inspect.signature(overload).parameters.values()]
            swig_check(kinds, [inspect.Parameter.POSITIONAL_ONLY])

    check_overloads(
        overloaded_merged,
        [
            {"x": "int", "return": "typing.Union[int, float]"},
            {"s": "typing.Optional[str]", "return": "typing.Optional[str]"},
        ],
    )

    check_overloads(
        overloaded_defaults,
        [
            {"x": "int", "y": "int", "return": "int"},
            {"x": "float", "return": "float"},
        ],
    )

    check_overloads(
        overloaded_differ,
        [
            {"x": "int", "return": "int"},
            {"x": "float", "y": "float", "return": "float"},
        ],
    )

    check_overloads(
        overloaded_ignored,
        [
            {"x": "int", "return": "int"},
            {"x": "int", "y": "int", "return": "int"},
            # No declaration for the char * overload, as it's not wrapped.
        ],
    )

    # When annotations are turned off for one overload,
    # still generate a @typing.overload if the others are annotated.
    check_overloads(
        overloaded_annotations_off,
        [
            {},  # The overload with annotations turned off.
            {"x": "int", "y": "int", "return": "int"},
        ],
    )

    # The data model requires these to return a string, so char * is not typing.Optional here
    sd = StringDunders()
    anno = get_annotations(sd.__str__)
    if anno != {"return": "str"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(sd.__repr__)
    if anno != {"return": "str"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(sd.__format__)
    if anno != {"spec": "typing.Optional[str]", "return": "str"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    # An ordinary char * returning method is unaffected
    anno = get_annotations(sd.not_a_dunder)
    if anno != {"return": "typing.Optional[str]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    ts = MakeShort(10)

    anno = get_annotations(MakeShort)
    if anno != {"x": "int", "return": "TemplateShort"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(ts.mymethod)
    if anno != {
        "arg2": "int",
        "tt": "typing.Optional[TemplateShort]",
        "return": "None",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    # No annotations
    anno = get_annotations(no_annotations)
    if anno != {}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(take_argv)
    if anno != {"argc": "typing.List[str]", "return": "None"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(take_argv_surround)
    if anno != {
        "before": "float",
        "argc": "typing.List[str]",
        "after": "int",
        "return": "None",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    def make_argcheck(exp, args):
        d = {arg: exp for arg in args}
        d["return"] = "None"
        return d

    anno = get_annotations(argcheck_bool)
    if anno != make_argcheck("bool", ["a_bool", "a_bool_cref"]):
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(argcheck_char)
    if anno != make_argcheck("str", ["a_char", "a_wchar", "a_char_cref"]):
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(argcheck_int)
    if anno != make_argcheck(
        "int",
        [
            "a_schar",
            "a_uchar",
            "a_short",
            "a_ushort",
            "a_int",
            "a_uint",
            "a_long",
            "a_ulong",
            "a_llong",
            "a_ullong",
            "a_size",
            "a_stdsize",
            "a_ptrdiff",
            "a_stdptrdiff",
            "a_short_cref",
            "a_int_cref",
            "a_size_cref",
            "a_stdsize_cref",
            "a_ptrdiff_cref",
            "a_stdptrdiff_cref",
        ],
    ):
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(argcheck_float)
    if anno != make_argcheck("float", ["a_float", "a_double", "a_double_cref"]):
        raise RuntimeError("annotations mismatch: {}".format(anno))

    # long double has no in/out typemaps of its own, so it is wrapped as a pointer
    anno = get_annotations(argcheck_long_double)
    if anno != make_argcheck(
        "SWIGTYPE_p_long_double", ["a_ldouble", "a_ldouble_cref"]
    ):
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(argcheck_complex)
    if anno != make_argcheck(
        "complex", ["a_cfloat", "a_cdouble", "a_cdouble_cref"]
    ):
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(argcheck_str)
    if anno != {
        "a_cstr": "typing.Optional[str]",
        "a_wcstr": "typing.Optional[str]",
        "a_stdstr": "str",
        "a_stdwstr": "str",
        "a_stdstr_cref": "str",
        "return": "None",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(argcheck_fnptr)
    if anno != make_argcheck("typing.Optional[SWIGTYPE_p_f_char_bool__int]", ["f"]):
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(argcheck_array)
    if anno != make_argcheck("typing.Optional[SWIGTYPE_p_float]", ["arr"]):
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(optional_square)
    if anno != {"return": "typing.Optional[int]", "i": "typing.Optional[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    swig_assert(optional_square(None) is None)
    swig_assert(optional_square(3) == 9)

    anno = get_annotations(docs_do_something_out_type)
    if anno != {"return": "int", "t": "typing.Union[int, float]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    my_struct = MyStruct()

    anno = get_annotations(my_struct.do_something)
    if anno != {
        "return": "None",
        "ref": "MyStruct",
        "ptr": "typing.Optional[MyStruct]",
        "cref": "MyStruct",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(use_typedefs)
    if anno != {
        "return": "None",
        "i": "int",
        "mt": "int",
        "cref_mst": "MyStruct",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(use_memberfn_ptr)
    if anno != {
        "return": "None",
        "ptr": "typing.Optional[SWIGTYPE_m_MyStruct__f_r_MyStruct_p_MyStruct_r_q_const__MyStruct__void]",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    # The name of a pointer to a const member function is that of its runtime type
    anno = get_annotations(use_const_memberfn_ptr)
    if anno != {
        "return": "None",
        "ptr": "typing.Optional[SWIGTYPE_m_MyStruct__q_const__f_r_MyStruct_p_MyStruct_r_q_const__MyStruct__void]",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(use_member_ptr)
    if anno != {
        "return": "None",
        "ptr": "typing.Optional[SWIGTYPE_m_OptionalInt__int]",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    # $*pytypename removes one pointer level: MyStruct ** -> MyStruct proxy name.
    anno = get_annotations(use_deref)
    if anno != {"return": "None", "pp": "typing.Optional[MyStruct]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(use_enums)
    if anno != {
        "return": "None",
        "me": "bool",
        "met": "bool",
        "moe": "int",
        "moet": "int",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    # A pytyping typemap using $pytypename should expand to int.
    anno = get_annotations(use_pytypename_enum)
    if anno != {"return": "None", "e": "typing.Optional[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(use_namespaced)
    if anno != {
        "return": "None",
        "ns1": "MyNamespaced1",
        "inner1": "MyInner",
        "inner_ns1": "typing.Optional[MyNamespaced2]",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(wrap_ptr)
    if anno != {"return": "typing.Optional[SWIGTYPE_p_void]", "val": "int"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    anno = get_annotations(unwrap_ptr)
    if anno != {"ptr": "typing.Optional[SWIGTYPE_p_void]", "return": "int"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(make_short_ref)
    if anno != {"return": "SWIGTYPE_p_short"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(make_short_cref)
    if anno != {"return": "int"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(make_struct_ref)
    if anno != {"return": "MyStruct"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(make_struct_cref)
    if anno != {"return": "MyStruct"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    # Class-typed member variables are wrapped as annotated properties.
    anno = get_annotations(HasClassMembers)
    if anno != {"member_value": "MyStruct", "member_pointer": "typing.Optional[MyStruct]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    # A forward-declared-only class has no proxy, so $pytypename falls back
    # to an opaque type wrapper class.
    anno = get_annotations(use_forward_only)
    if anno != {"return": "None", "fp": "typing.Optional[SWIGTYPE_p_ForwardOnly]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    check_overloads(
        Overloader.__init__,
        [
            {"return": "None"},
            {"arg2": "typing.Optional[SWIGTYPE_p_void]", "return": "None"},
            {"arg2": "int", "return": "None"},
        ],
        {"args": "typing.Any", "return": "None"},
    )

    check_overloads(
        Overloader.inside,
        [
            {"str": "typing.Optional[str]", "return": "bool"},
            {
                "before": "int",
                "argc": "typing.List[str]",
                "foo": "int",
                "bar": "int",
                "return": "int",
            },
        ],
    )

    # Only has default parameters, so there shouldn't be any @typing.overloads.
    swig_check(
        get_annotations(Overloader.withDefaults1),
        {"foo": "int", "bar": "int", "return": "None"},
    )
    check_overloads(Overloader.withDefaults1, [])

    # Only default parameters, but this has a default parameter that can't be expressed in the function signature,
    # so the function takes *args. It is declared with '...' as the default value for type checkers, see below.
    if not swig_annotations_in_stub():
        swig_check(get_annotations(Overloader.withDefaults2), {"args": "typing.Any", "return": "None"})
    check_overloads(Overloader.withDefaults2, [])

    # This has default parameters in overloads. It should have one @typing.overload per C++ overload.
    check_overloads(
        Overloader.withDefaultsOverload,
        [
            {
                "bar": "int",
                "return": "None",
            },
            {
                "ms": "MyStruct",
                "bar": "int",
                "return": "None",
            },
        ],
    )

    check_overloads(
        Overloader.staticOverload,
        [
            {"arg1": "int", "return": "None"},
            {
                "arg1": "str",
                "arg2": "typing.Optional[SWIGTYPE_p_int]",
                "return": "bool",
            },
        ],
    )

    # The dispatcher is a static method when the last overload is static
    check_overloads(
        Overloader.mixedStaticLast,
        [] if is_python_builtin() else [
            {"self": "Overloader", "x": "int", "return": "int"},
            {"x": "int", "y": "int", "return": "int"},
        ],
    )
    # Otherwise it is an instance method, which the static overloads cannot be called as
    check_overloads(Overloader.mixedInstanceLast, [])

    import python_annotations_typing

    # A *args dispatcher is declared with its parameters for type checkers, in the .pyi or in
    # the 'if typing.TYPE_CHECKING:' branch of the .py
    def type_checking_declaration(qualname):
        import ast
        filename = "python_annotations_typing.pyi" if swig_annotations_in_stub() else python_annotations_typing.__file__
        with open(filename) as source_file:
            body = ast.parse(source_file.read()).body
        *scopes, name = qualname.split(".")
        for scope in scopes:
            body = next(node for node in body if isinstance(node, ast.ClassDef) and node.name == scope).body
        nodes = []
        for node in body:
            if isinstance(node, ast.If) and isinstance(node.test, ast.Attribute) and node.test.attr == "TYPE_CHECKING":
                nodes += node.body
            else:
                nodes.append(node)
        node = next(node for node in nodes if isinstance(node, ast.FunctionDef) and node.name == name)
        posonlyargs = getattr(node.args, "posonlyargs", [])
        return {
            "positional-only": [arg.arg for arg in posonlyargs],
            "annotations": {arg.arg: ast.literal_eval(arg.annotation) for arg in posonlyargs + node.args.args if arg.annotation},
            "defaults": [Ellipsis if type(default).__name__ == "Ellipsis" else ast.literal_eval(default) for default in node.args.defaults],
            "return": ast.literal_eval(node.returns),
        }

    posonly = sys.version_info >= (3, 8)
    swig_check(type_checking_declaration("compact_defaults"),
               {"positional-only": ["x", "y"] if posonly else [], "annotations": {"x": "int", "y": "int"}, "defaults": [1], "return": "int"})
    swig_check(type_checking_declaration("compact_keywords"),
               {"positional-only": [], "annotations": {"x": "int", "y": "int"}, "defaults": [1], "return": "int"})
    swig_check(type_checking_declaration("Compact.__init__"),
               {"positional-only": ["self", "value"] if posonly else [], "annotations": {"value": "int"}, "defaults": [3], "return": "None"})
    swig_check(type_checking_declaration("Compact.scaled"),
               {"positional-only": ["self", "factor"] if posonly else [], "annotations": {"factor": "int"}, "defaults": [2], "return": "int"})
    swig_check(type_checking_declaration("Compact.twice"),
               {"positional-only": ["x"] if posonly else [], "annotations": {"x": "int"}, "defaults": [1], "return": "int"})
    # A default value that cannot be written in Python is declared as '...'
    swig_check(type_checking_declaration("Overloader.withDefaults2"),
               {"positional-only": ["self", "foo", "bar"] if posonly else [], "annotations": {"foo": "int", "bar": "Overloader"}, "defaults": [Ellipsis], "return": "None"})
    swig_check(type_checking_declaration("typemap_default"),
               {"positional-only": ["defaulted_by_typemap"] if posonly else [], "annotations": {"defaulted_by_typemap": "int"}, "defaults": [Ellipsis], "return": "int"})
    # Python has no parameter with a default value before one without
    swig_check(type_checking_declaration("typemap_default_first"),
               {"positional-only": [], "annotations": {}, "defaults": [], "return": "int"})
    check_overloads(
        compact_overloaded,
        [
            {"x": "int", "y": "int", "return": "int"},
            {"s": "typing.Optional[str]", "return": "typing.Optional[str]"},
        ],
    )

    # Only a module level dispatcher after overload declarations is decorated,
    # so type checkers check the calls to other dispatchers.
    if not swig_annotations_in_stub():
        import inspect
        source = inspect.getsource(python_annotations_typing)
        swig_assert("@_swig_dispatch\ndef overloaded_order(*args: \"typing.Any\")" in source, "overloaded dispatcher not decorated")
        swig_assert("@_swig_dispatch\ndef compact_defaults(" not in source, "compactdefaultargs dispatcher decorated")

    # A class-typed %constant is annotated at module level.
    if get_annotations(python_annotations_typing).get("CONST_STRUCT") != "typing.Optional[MyStruct]":
        raise RuntimeError("annotations mismatch: {}".format(get_annotations(python_annotations_typing)))

    # The type wrapper classes referenced by the annotations above (the
    # SWIGTYPE_* opaque types) are declared only for static type checkers
    # under 'if typing.TYPE_CHECKING' and must not exist at runtime.
    for name in [
        "SWIGTYPE_p_void", "SWIGTYPE_p_int", "SWIGTYPE_p_short",
        "SWIGTYPE_p_float", "SWIGTYPE_p_f_char_bool__int",
        "SWIGTYPE_p_ForwardOnly",
    ]:
        swig_assert(not hasattr(python_annotations_typing, name))

    anno = get_annotations(argoutVoidSingleAppend)
    if anno != {"arg": "bool", "return": "int"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_assert(isinstance(argoutVoidSingleAppend(True), int))

    anno = get_annotations(argoutBoolSingleAppend)
    if anno != {"arg": "bool", "return": "typing.List[typing.Union[bool, int]]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_assert(isinstance(argoutBoolSingleAppend(True), list))

    anno = get_annotations(argoutVoidAppendTwice)
    if anno != {"arg": "bool", "return": "typing.List[typing.Union[int, int]]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_assert(isinstance(argoutVoidAppendTwice(True), list))

    anno = get_annotations(argoutBoolAppendTwice)
    if anno != {"arg": "bool", "return": "typing.List[typing.Union[bool, int, int]]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_assert(isinstance(argoutBoolAppendTwice(True), list))

    # __init__ always returns None in Python, even when the constructor has a parameter using an argout typemap
    anno = get_annotations(ArgoutConstructor.__init__)
    swig_check(anno.get("return"), "None")
    swig_check(ArgoutConstructor(7).value, 7)

    # numoutputs=0 says the argout typemap returns nothing of its own
    anno = get_annotations(argoutBoolCheckOnly)
    if anno != {"arg": "bool", "return": "bool"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolCheckOnly(True), True)

    anno = get_annotations(argoutVoidCheckOnly)
    if anno != {"arg": "bool", "return": "None"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutVoidCheckOnly(True), None)

    anno = get_annotations(argoutBoolCheckAndAppend)
    if anno != {"arg": "bool", "return": "typing.List[typing.Union[bool, int]]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolCheckAndAppend(True), [True, 42])

    # overwrite=1 says the argout typemap discards everything returned before it
    anno = get_annotations(argoutVoidReplace)
    if anno != {"arg": "bool", "return": "str"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutVoidReplace(True), "replaced42")

    anno = get_annotations(argoutBoolReplace)
    if anno != {"arg": "bool", "return": "str"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolReplace(True), "replaced42")

    # the last overwriting typemap wins
    anno = get_annotations(argoutVoidReplaceTwice)
    if anno != {"arg": "bool", "return": "str"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutVoidReplaceTwice(True), "replaced43")

    anno = get_annotations(argoutBoolReplaceTwice)
    if anno != {"arg": "bool", "return": "str"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolReplaceTwice(True), "replaced43")

    anno = get_annotations(argoutBoolAppendThenReplace)
    if anno != {"arg": "bool", "return": "str"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolAppendThenReplace(True), "replaced43")

    anno = get_annotations(argoutBoolReplaceThenAppend)
    if anno != {"arg": "bool", "return": "typing.List[typing.Union[str, int]]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolReplaceThenAppend(True), ["replaced42", 43])

    # container="tuple" says the argout typemaps build a tuple rather than a list.
    # A single returned value is not put in a container at all
    anno = get_annotations(argoutVoidTupleSingle)
    if anno != {"return": "int"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutVoidTupleSingle(), 42)

    anno = get_annotations(argoutBoolTupleSingle)
    if anno != {"arg": "bool", "return": "typing.Tuple[bool, int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolTupleSingle(True), (True, 42))

    anno = get_annotations(argoutVoidTupleTwice)
    if anno != {"return": "typing.Tuple[int, int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutVoidTupleTwice(), (42, 43))

    anno = get_annotations(argoutBoolTupleTwice)
    if anno != {"arg": "bool", "return": "typing.Tuple[bool, int, int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolTupleTwice(True), (True, 42, 43))

    # an overwriting typemap builds its container itself, so a single value is in it too,
    # unlike a container that is only appended into
    anno = get_annotations(argoutVoidTupleReplaceOnly)
    if anno != {"return": "typing.Tuple[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutVoidTupleReplaceOnly(), (41,))

    anno = get_annotations(argoutBoolTupleReplaceOnly)
    if anno != {"arg": "bool", "return": "typing.Tuple[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolTupleReplaceOnly(True), (41,))

    anno = get_annotations(argoutBoolListReplaceOnly)
    if anno != {"arg": "bool", "return": "typing.List[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolListReplaceOnly(True), [41])

    # an overwriting typemap sets the container the argout typemaps after it append into
    anno = get_annotations(argoutBoolTupleReplaceThenAppend)
    if anno != {"arg": "bool", "return": "typing.Tuple[int, int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolTupleReplaceThenAppend(True), (41, 42))

    # argout typemaps naming different containers get the catch-all type (warning 478).
    # Whichever typemap runs first holds everything returned before it, so the same two
    # typemaps in the opposite order nest the returned values the opposite way round.
    anno = get_annotations(argoutBoolTupleThenAppend)
    if anno != {"arg": "bool", "return": "typing.Any"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolTupleThenAppend(True), [(True, 42), 43])

    anno = get_annotations(argoutBoolAppendThenTuple)
    if anno != {"arg": "bool", "return": "typing.Any"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolAppendThenTuple(True), ([True, 43], 42))

    # the python:annotations:catchall feature supplies the type SWIG cannot work out
    anno = get_annotations(argoutBoolTupleThenAppendTyped)
    if anno != {"arg": "bool", "return": "typing.List[typing.Union[typing.Tuple[bool, int], int]]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolTupleThenAppendTyped(True), [(True, 42), 43])

    # a container Python does not know how to annotate gets the catch-all type, without any
    # warning as the argout typemaps agree on it. One value is not in a container at all.
    anno = get_annotations(argoutStrOneChar)
    if anno != {"return": "str"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutStrOneChar(), "a")

    anno = get_annotations(argoutStrTwoChars)
    if anno != {"return": "typing.Any"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutStrTwoChars(), "ab")

    anno = get_annotations(argoutStrResultAndTwoChars)
    if anno != {"return": "typing.Any"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutStrResultAndTwoChars(), "Zab")

    # the python:annotations:catchall feature supplies the type for it too
    anno = get_annotations(argoutStrTwoCharsTyped)
    if anno != {"return": "str"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutStrTwoCharsTyped(), "ab")

    anno = get_annotations(argoutMultiarg)
    if anno != {"return": "typing.List[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_assert(isinstance(argoutMultiarg(), list))

    anno = get_annotations(argoutBoolMultiarg)
    if anno != {"arg": "bool", "return": "typing.List[typing.Union[bool, typing.List[int]]]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolMultiarg(True), [True, []])

    anno = get_annotations(argoutMultiargAfterFirst)
    if anno != {"first": "int", "return": "typing.List[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutMultiargAfterFirst(1), [])

    anno = get_annotations(argoutBoolMultiargAfterFirst)
    if anno != {"first": "int", "return": "typing.List[typing.Union[bool, typing.List[int]]]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolMultiargAfterFirst(2), [True, []])

    anno = get_annotations(argoutMultiargBetweenFirstLast)
    if anno != {"first": "int", "last": "float", "return": "typing.List[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutMultiargBetweenFirstLast(3, 4.0), [])

    anno = get_annotations(argoutBoolMultiargBetweenFirstLast)
    if anno != {"first": "int", "last": "float", "return": "typing.List[typing.Union[bool, typing.List[int]]]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolMultiargBetweenFirstLast(5, 6.0), [True, []])

    # numoutputs=0 on the out typemap suppresses the function return value - the case in
    # issue #3084. Only the argout values are returned, so a single one is not put in a list
    anno = get_annotations(argoutSuppressedSingleAppend)
    if anno != {"code": "int", "return": "int"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutSuppressedSingleAppend(0), 42)

    anno = get_annotations(argoutSuppressedAppendTwice)
    if anno != {"code": "int", "return": "typing.List[typing.Union[int, int]]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutSuppressedAppendTwice(0), [42, 43])

    # a suppressed return value and an argout typemap returning nothing leaves no values
    anno = get_annotations(argoutSuppressedCheckOnly)
    if anno != {"code": "int", "return": "None"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutSuppressedCheckOnly(0), None)

    # the return value is suppressed even when there is no argout typemap at all
    anno = get_annotations(argoutSuppressedNoArgout)
    if anno != {"code": "int", "return": "None"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutSuppressedNoArgout(0), None)

    # an overwriting multi-argument argout typemap - the case in issue #3469. The type the
    # typemap builds is the whole return type, it is not nested inside another list
    anno = get_annotations(argoutMultiargReplace)
    if anno != {"return": "typing.List[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutMultiargReplace(), [])

    anno = get_annotations(argoutBoolMultiargReplace)
    if anno != {"arg": "bool", "return": "typing.List[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolMultiargReplace(True), [])

    anno = get_annotations(argoutMultiargReplaceAfterFirst)
    if anno != {"first": "int", "return": "typing.List[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutMultiargReplaceAfterFirst(1), [])

    anno = get_annotations(argoutBoolMultiargReplaceAfterFirst)
    if anno != {"first": "int", "return": "typing.List[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolMultiargReplaceAfterFirst(2), [])

    anno = get_annotations(argoutMultiargReplaceBetweenFirstLast)
    if anno != {"first": "int", "last": "float", "return": "typing.List[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutMultiargReplaceBetweenFirstLast(3, 4.0), [])

    anno = get_annotations(argoutBoolMultiargReplaceBetweenFirstLast)
    if anno != {"first": "int", "last": "float", "return": "typing.List[int]"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))
    swig_check(argoutBoolMultiargReplaceBetweenFirstLast(5, 6.0), [])

    # OUTPUT is not a parameter of the wrapped function and always returns a value
    anno = get_annotations(singleOutput)
    if anno != {"x": "int", "y": "int", "return": "int"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    # The pointer form of INPUT accepts a null pointer, which is None, as well as a value
    anno = get_annotations(twoInputs)
    if anno != {
        "IN1": "typing.Optional[int]",
        "IN2": "typing.Optional[int]",
        "return": "bool",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    # INOUT returns what it was given, so it returns None when given None
    anno = get_annotations(inout)
    if anno != {
        "x": "int",
        "INOUT": "typing.Optional[int]",
        "return": "typing.Optional[int]",
    }:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    # The reference forms reject a null pointer, so they take and return a plain value
    anno = get_annotations(refInput)
    if anno != {"refIn": "int", "return": "None"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(refOutput)
    if anno != {"return": "int"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    anno = get_annotations(refInout)
    if anno != {"refInOut": "int", "return": "int"}:
        raise RuntimeError("annotations mismatch: {}".format(anno))

    # std::vector annotations: Iterable on input, Tuple on output (value and const ref),
    # and the proxy class for non-const ref and pointer forms.
    swig_check(
        get_annotations(identity_vector),
        {"return": "typing.Tuple[int, ...]", "v": "collections.abc.Iterable[int]"},
    )
    swig_assert(isinstance(identity_vector([1, 2]), tuple))

    swig_check(
        get_annotations(identity_vector_cref),
        {"return": "typing.Tuple[int, ...]", "v": "collections.abc.Iterable[int]"},
    )
    swig_assert(isinstance(identity_vector_cref([1, 2]), tuple))

    swig_check(
        get_annotations(identity_nest_vector),
        {
            "return": "typing.Tuple[typing.Tuple[int, ...], ...]",
            "v": "collections.abc.Iterable[collections.abc.Iterable[int]]",
        },
    )
    res = identity_nest_vector([[1, 2], [3, 4]])
    swig_assert(isinstance(res, tuple) and isinstance(res[0], tuple))

    swig_check(
        get_annotations(identity_nest_vector_cref),
        {
            "return": "typing.Tuple[typing.Tuple[int, ...], ...]",
            "v": "collections.abc.Iterable[collections.abc.Iterable[int]]",
        },
    )
    res = identity_nest_vector_cref([[1, 2], [3, 4]])
    swig_assert(isinstance(res, tuple) and isinstance(res[0], tuple))

    swig_check(
        get_annotations(identity_vector_ref),
        {"return": "IntVector", "v": "IntVector"},
    )
    swig_check(
        get_annotations(identity_vector_ptr),
        {"return": "typing.Optional[IntVector]", "v": "typing.Optional[IntVector]"},
    )
    swig_check(
        get_annotations(identity_vector_cptr),
        {"return": "typing.Optional[IntVector]", "v": "typing.Optional[IntVector]"},
    )

    # Template specializations: bool, pointer, const pointer, struct, pointer to vector, asymmetric out type
    swig_check(
        get_annotations(identity_bool_vector),
        {"return": "typing.Tuple[bool, ...]", "v": "collections.abc.Iterable[bool]"},
    )
    swig_assert(isinstance(identity_bool_vector([True, False]), tuple))

    swig_check(
        get_annotations(identity_int_ptr_vector),
        {
            "return": "typing.Tuple[typing.Optional[SWIGTYPE_p_int], ...]",
            "v": "collections.abc.Iterable[typing.Optional[SWIGTYPE_p_int]]",
        },
    )
    swig_check(
        get_annotations(identity_const_int_ptr_vector),
        {
            "return": "typing.Tuple[typing.Optional[SWIGTYPE_p_int], ...]",
            "v": "collections.abc.Iterable[typing.Optional[SWIGTYPE_p_int]]",
        },
    )
    swig_check(
        get_annotations(identity_struct_vector),
        {
            "return": "typing.Tuple[MyStruct, ...]",
            "v": "collections.abc.Iterable[MyStruct]",
        },
    )
    swig_check(
        get_annotations(identity_struct_ptr_vector),
        {
            "return": "typing.Tuple[typing.Optional[MyStruct], ...]",
            "v": "collections.abc.Iterable[typing.Optional[MyStruct]]",
        },
    )
    swig_check(
        get_annotations(identity_const_struct_ptr_vector),
        {
            "return": "typing.Tuple[typing.Optional[MyStruct], ...]",
            "v": "collections.abc.Iterable[typing.Optional[MyStruct]]",
        },
    )
    swig_check(
        get_annotations(identity_vector_ptr_vector),
        {
            "return": "typing.Tuple[typing.Optional[IntVector], ...]",
            "v": "collections.abc.Iterable[typing.Optional[IntVector]]",
        },
    )
    swig_check(
        get_annotations(identity_mytype_vector),
        {
            "return": "typing.Tuple[int, ...]",
            "v": "collections.abc.Iterable[typing.Union[int, float]]",
        },
    )

    swig_check(
        get_annotations(identity_price_vector),
        {
            "return": "typing.Tuple[decimal.Decimal, ...]",
            "v": "collections.abc.Iterable[decimal.Decimal]",
        },
    )
    swig_check(get_annotations(identity_date), {"return": "datetime.date", "d": "typing.Union[datetime.date, str]"})

    # std::pair annotations: a tuple of the two element types on input and output (value and const ref)
    swig_check(
        get_annotations(identity_pair),
        {"return": "typing.Tuple[int, int]", "v": "typing.Tuple[int, int]"},
    )
    swig_assert(identity_pair((1, 2)) == (1, 2))

    swig_check(
        get_annotations(identity_pair_cref),
        {"return": "typing.Tuple[int, int]", "v": "typing.Tuple[int, int]"},
    )
    swig_assert(identity_pair_cref((1, 2)) == (1, 2))

    # std::set annotations: Iterable on input, Tuple on output (value and const ref)
    swig_check(
        get_annotations(identity_set),
        {"return": "typing.Tuple[int, ...]", "v": "collections.abc.Iterable[int]"},
    )
    swig_assert(identity_set((3, 1, 2)) == (1, 2, 3))

    swig_check(
        get_annotations(identity_set_cref),
        {"return": "typing.Tuple[int, ...]", "v": "collections.abc.Iterable[int]"},
    )
    swig_assert(identity_set_cref((3, 1, 2)) == (1, 2, 3))

    # std::map annotations: Dict on input, the wrapped map class on output when instantiated (value and const ref)
    swig_check(
        get_annotations(identity_map),
        {"return": "IntStringMap", "v": "typing.Dict[int, str]"},
    )
    swig_assert(identity_map({1: "a"})[1] == "a")

    swig_check(
        get_annotations(identity_map_cref),
        {"return": "IntStringMap", "v": "typing.Dict[int, str]"},
    )
    swig_assert(identity_map_cref({1: "a"})[1] == "a")

    # std::list and std::deque annotations: Iterable on input, Tuple on output (value and const ref)
    swig_check(
        get_annotations(identity_list),
        {"return": "typing.Tuple[int, ...]", "v": "collections.abc.Iterable[int]"},
    )
    swig_assert(identity_list((3, 1, 2)) == (3, 1, 2))

    swig_check(
        get_annotations(identity_list_cref),
        {"return": "typing.Tuple[int, ...]", "v": "collections.abc.Iterable[int]"},
    )
    swig_assert(identity_list_cref((3, 1, 2)) == (3, 1, 2))

    swig_check(
        get_annotations(identity_deque),
        {"return": "typing.Tuple[int, ...]", "v": "collections.abc.Iterable[int]"},
    )
    swig_assert(identity_deque((3, 1, 2)) == (3, 1, 2))

    swig_check(
        get_annotations(identity_deque_cref),
        {"return": "typing.Tuple[int, ...]", "v": "collections.abc.Iterable[int]"},
    )
    swig_assert(identity_deque_cref((3, 1, 2)) == (3, 1, 2))

    # The modules in the import attributes are imported once each, for type checkers only in the .py file
    modules = ["collections.abc", "decimal", "datetime"]
    if swig_annotations_in_stub():
        with open("python_annotations_typing.pyi") as stub_f:
            stub_source = stub_f.read()
        imports = "import typing\n" + "".join("import " + m + "\n" for m in modules)
        swig_assert(imports in stub_source, "imports missing from .pyi")
        for m in modules:
            swig_check(stub_source.count("import " + m + "\n"), 1)
        swig_assert("TYPE_CHECKING" not in stub_source, ".pyi should not use TYPE_CHECKING")
    else:
        with open(python_annotations_typing.__file__) as py_f:
            py_source = py_f.read()
        imports = "if typing.TYPE_CHECKING:\n" + "".join("    import " + m + "\n" for m in modules)
        swig_assert(imports in py_source, "imports missing from .py")
        for m in modules:
            swig_check(py_source.count("import " + m + "\n"), 1)

# The annotations above describe what the typemaps really accept and return
swig_check(twoInputs(None, None), True)
swig_check(inout(1, None), None)
swig_check(inout(1, 5), 5)
with swig_assert_raises(TypeError):
    refInput(None)
with swig_assert_raises(TypeError):
    refInout(None)
