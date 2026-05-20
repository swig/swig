require_to_globs("li_std_tuple")

local t = make_int_double(3, 4.5)
assert(sum_pair_values(t) == 7.5)

local t5 = pass_tuples(make_int_double(1, 2.5), make_int_double(10, 20.0))
assert(sum_pair_values(t5) == 33.5)
