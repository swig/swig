require_to_globs("li_std_optional")

assert(optional_value_or(make_optional(10), 99) == 10)
assert(optional_value_or(make_empty_optional(), 99) == 99)
