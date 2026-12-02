require_to_globs("lua_typemaps_overload")

assert(over(1) == "over(int *INPUT)")
assert(over_ref(2) == "over_ref(int &INPUT)")
assert(over_const(3) == "over_const(const int *INPUT)")
assert(over_bool(true) == "over_bool(bool *INPUT)")

f = OverloadFoo()
assert(over(f) == "over(OverloadFoo *)")
assert(over_ref(f) == "over_ref(OverloadFoo *)")
assert(over_const(f) == "over_const(OverloadFoo *)")
assert(over_bool(f) == "over_bool(OverloadFoo *)")

assert(over_inout(21) == 42)
over_inout(f)
