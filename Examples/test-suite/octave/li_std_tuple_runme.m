if exist("crash_dumps_octave_core", "builtin")
  crash_dumps_octave_core(0);
endif

li_std_tuple;

t = make_int_double(3, 4.5);
if (sum_pair_values(t) != 7.5)
  error("bad sum_pair_values");
endif

t5 = pass_tuples(make_int_double(1, 2.5), make_int_double(10, 20.0));
if (sum_pair_values(t5) != 33.5)
  error("bad pass_tuples");
endif
