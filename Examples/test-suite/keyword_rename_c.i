/*
 * Test reserved keyword renaming
 */

%module keyword_rename_c

%{
#ifdef __sun
/* Include the system declaration before aliasing the fixture identifier. */
#include <unistd.h>
#define yield swig_test_yield
#endif
%}

%include "keyword_rename.i"
