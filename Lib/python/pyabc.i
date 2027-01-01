%define %pythonabc(Type, Abc)
  %feature("python:abc", Abc, import="collections.abc") Type;
%enddef
%pythonabc(std::vector, "collections.abc.MutableSequence");
%pythonabc(std::list, "collections.abc.MutableSequence");
%pythonabc(std::map, "collections.abc.MutableMapping");
%pythonabc(std::multimap, "collections.abc.MutableMapping");
%pythonabc(std::set, "collections.abc.MutableSet");
%pythonabc(std::multiset, "collections.abc.MutableSet");
