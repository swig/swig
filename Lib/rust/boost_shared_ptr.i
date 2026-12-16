/* -----------------------------------------------------------------------------
 * boost_shared_ptr.i
 *
 * Shared pointer typemaps for Rust. Define SWIG_SHARED_PTR_NAMESPACE to choose
 * std or boost, matching the C# library layout.
 * ----------------------------------------------------------------------------- */

#ifndef SWIG_SHARED_PTR_NAMESPACE
#define SWIG_SHARED_PTR_NAMESPACE boost
#endif

#ifndef SWIG_SHARED_PTR_TYPEMAPS
#define SWIG_SHARED_PTR_TYPEMAPS(CONST, TYPE...) SWIG_RUST_SHARED_PTR_TYPEMAPS(CONST, TYPE)
#endif

%define SWIG_RUST_SHARED_PTR_TYPEMAPS(CONST, TYPE...)
%naturalvar TYPE;
%naturalvar SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >;

%feature("unref") TYPE "(void)arg1; delete smartarg1;"

%typemap(in) CONST TYPE ($&1_type argp = 0) %{
  argp = ((SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *)$input) ? ((SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *)$input)->get() : 0;
  $1 = *argp;
%}
%typemap(out) CONST TYPE %{ $result = new SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >(new $1_ltype($1)); %}

%typemap(in) CONST TYPE * (SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *smartarg = 0) %{
  smartarg = (SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *)$input;
  $1 = (TYPE *)(smartarg ? smartarg->get() : 0);
%}
%typemap(out, fragment="SWIG_null_deleter") CONST TYPE * %{
  $result = $1 ? new SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >($1 SWIG_NO_NULL_DELETER_$owner) : 0;
%}

%typemap(in) CONST TYPE & %{
  $1 = ($1_ltype)(((SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *)$input) ? ((SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *)$input)->get() : 0);
%}
%typemap(out, fragment="SWIG_null_deleter") CONST TYPE & %{
  $result = new SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >($1 SWIG_NO_NULL_DELETER_$owner);
%}

%typemap(in) TYPE *CONST& ($*1_ltype temp = 0) %{
  temp = (TYPE *)(((SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *)$input) ? ((SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *)$input)->get() : 0);
  $1 = &temp;
%}
%typemap(out, fragment="SWIG_null_deleter") TYPE *CONST& %{
  $result = *$1 ? new SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >(*$1 SWIG_NO_NULL_DELETER_$owner) : 0;
%}

// A Rust proxy of TYPE always holds a smart pointer, which the Rust side frees
%typemap(directorin) CONST TYPE %{
  $input = new SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >(new $1_ltype(SWIG_STD_MOVE($1)));
%}
%typemap(directorin) CONST TYPE * %{
  $input = $1 ? new SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >($1 SWIG_NO_NULL_DELETER_0) : 0;
%}
%typemap(directorin) CONST TYPE & %{
  $input = new SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >(&$1 SWIG_NO_NULL_DELETER_0);
%}
%typemap(directorin) TYPE *CONST& %{
  $input = $1 ? new SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >($1 SWIG_NO_NULL_DELETER_0) : 0;
%}

// The Rust side hands over its smart pointer. Returning a pointer or reference keeps it, so that the object stays alive.
%typemap(directorout) CONST TYPE %{
  SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *swig_smart_result = (SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *)$input;
  if (!swig_smart_result || !*swig_smart_result) {
    delete swig_smart_result;
    Swig::DirectorTypeMismatchException::raise("Unexpected null return for type $1_type");
  }
  $result = *swig_smart_result->get();
  delete swig_smart_result;
%}
%typemap(directorout) CONST TYPE * %{
  $result = $input ? ($1_ltype)((SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *)$input)->get() : 0;
%}
%typemap(directorout) CONST TYPE & %{
  if (!$input || !*(SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *)$input) {
    Swig::DirectorTypeMismatchException::raise("Unexpected null return for type $1_type");
  }
  $result = ($1_ltype)((SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *)$input)->get();
%}

%typemap(in) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > %{ if ($input) $1 = *($&1_ltype)$input; %}
%typemap(out) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > %{
  {
    $1_ltype *swig_smart_result = new $1_ltype($1);
    if (!*swig_smart_result) {
      delete swig_smart_result;
      swig_smart_result = 0;
    }
    $result = swig_smart_result;
  }
%}

// Every smart pointer returned is a new copy, as the proxy frees it
%typemap(in) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > & ($*1_ltype tempnull) %{
  $1 = $input ? ($1_ltype)$input : &tempnull;
%}
%typemap(out) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > & %{ $result = *$1 ? new $*1_ltype(*$1) : 0; %}

%typemap(in) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > * ($*1_ltype tempnull) %{
  $1 = $input ? ($1_ltype)$input : &tempnull;
%}
%typemap(out) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > * %{
  $result = ($1 && *$1) ? new $*1_ltype(*$1) : 0;
  if ($owner) delete $1;
%}

%typemap(in) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *& (SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > tempnull, $*1_ltype temp = 0) %{
  temp = $input ? ($*1_ltype)$input : &tempnull;
  $1 = &temp;
%}
%typemap(out) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *& %{
  $result = (*$1 && **$1) ? new SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >(**$1) : 0;
%}

%typemap(directorin) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > %{
  $input = $1 ? (void *)new $1_ltype($1) : 0;
%}
%typemap(directorin) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > & %{
  $input = $1 ? (void *)&$1 : 0;
%}
%typemap(directorin) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > * %{
  $input = ($1 && *$1) ? (void *)$1 : 0;
%}
%typemap(directorin) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *&,
                     SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *const& %{
  $input = ($1 && *$1) ? (void *)$1 : 0;
%}
%typemap(directorout) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > %{
  $&1_ltype swig_smart_result = ($&1_ltype)$input;
  $result = swig_smart_result ? *swig_smart_result : $1_ltype();
  delete swig_smart_result;
%}

%typemap(ctype) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >,
                SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > &,
                SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *,
                SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *& "void *"
%typemap(imtype, out="*mut c_void") SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >,
                                    SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > &,
                                    SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *,
                                    SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *& "*mut c_void"
%typemap(rusttype) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >,
                  SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > &,
                  SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *,
                  SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *& "*mut c_void"
%typemap(rustin) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >,
                 SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > &,
                 SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *,
                 SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *& "$rustinput.as_mut_ptr()"
%typemap(rustout) SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE >,
                  SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > &,
                  SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *,
                  SWIG_SHARED_PTR_QNAMESPACE::shared_ptr< CONST TYPE > *& {
  let ptr = $imcall;
  rust_check_exception();
  TYPE::from_raw_owned_unchecked(ptr, true)
}
%enddef

%include <shared_ptr.i>
