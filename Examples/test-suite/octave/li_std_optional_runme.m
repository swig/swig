if exist("crash_dumps_octave_core", "builtin")
  crash_dumps_octave_core(0);
endif

li_std_optional;

if (optional_value_or(make_optional(10), 99) != 10)
  error("bad optional_value_or with value");
endif

if (optional_value_or(make_empty_optional(), 99) != 99)
  error("bad optional_value_or with empty");
endif
