tv = require("typemap_variables")
catch_undef_globs()

a = tv.StructA()
b = tv.StructB()

a.member = 42
assert(a:member_has_expected_value())
b.member = 99
assert(b:member_has_expected_value())
