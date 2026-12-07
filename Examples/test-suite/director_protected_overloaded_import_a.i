%module(directors="1", allprotected="1") director_protected_overloaded_import_a

%{
#include "director_protected_overloaded_import_a.h"
%}

%feature("director") PluginBase;

%include "director_protected_overloaded_import_a.h"
