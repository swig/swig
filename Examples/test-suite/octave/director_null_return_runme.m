# do not dump Octave core
if exist("crash_dumps_octave_core", "builtin")
  crash_dumps_octave_core(0);
endif

director_null_return

NoOverride=@() subclass(NullReturnBase());
ReturnsNull=@() subclass(NullReturnBase(),"get_pointer",@(self) []);

if (!is_null_via_director(NullReturnBase()))
  error("NullReturnBase.get_pointer() should return a null pointer")
endif
if (!is_null_via_director(NoOverride()))
  error("NoOverride.get_pointer() should return a null pointer")
endif
if (!is_null_via_director(ReturnsNull()))
  error("[] should be seen as a null pointer by C++")
endif
