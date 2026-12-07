%module(directors="1", allprotected="1") director_protected_overloaded_import_b

%{
#include "director_protected_overloaded_import_b.h"
%}

%feature("director") PluginBase;
%feature("director") myPlugin;

%import(module="director_protected_overloaded_import_a") "director_protected_overloaded_import_a.h"

%include "director_protected_overloaded_import_b.h"
