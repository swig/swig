/* -----------------------------------------------------------------------------
 * std_optional.i
 *
 * std::optional<T> typemaps for Rust.
 * ----------------------------------------------------------------------------- */

%{
#include <optional>
#include <string>
%}

/* Declared so that %naturalvar can be attached to instantiations, which makes member variables use the typemaps below */
namespace std {
template<class T> class optional {};
}

/* %optional(TYPE) maps std::optional of a wrapped class TYPE to Option<TYPE>. */
%define %optional(TYPE...)
%naturalvar std::optional<TYPE >;
%template() std::optional<TYPE >;
%typemap(ctype) std::optional<TYPE >, const std::optional<TYPE > & "void *"
%typemap(imtype, out="*mut c_void") std::optional<TYPE >, const std::optional<TYPE > & "*mut c_void"
%typemap(rusttype) std::optional<TYPE >, const std::optional<TYPE > & "Option<$rustname(TYPE)>"
%typemap(in) const std::optional<TYPE > & (TYPE *argp = 0, std::optional<TYPE > temp) %{
  argp = (TYPE *)$input;
  if (argp) {
    temp = *argp;
    delete argp;
  }
  $1 = &temp;
%}
%typemap(out) const std::optional<TYPE > & %{
  $result = *$1 ? (void *)new TYPE(**$1) : 0;
%}
%typemap(in) std::optional<TYPE > (TYPE *argp = 0) %{
  argp = (TYPE *)$input;
  if (argp) {
    $1 = *argp;
    delete argp;
  } else {
    $1 = std::nullopt;
  }
%}
%typemap(out) std::optional<TYPE > %{
  std::optional<TYPE > swig_optional_result = $1;
  $result = swig_optional_result ? (void *)new TYPE(*swig_optional_result) : 0;
%}
%typemap(rustin) std::optional<TYPE >, const std::optional<TYPE > & "$rustinput.map_or(std::ptr::null_mut(), |value| value.into_raw())"
%typemap(rustout) std::optional<TYPE >, const std::optional<TYPE > & {
  let ptr = $imcall;
  rust_check_exception();
  if ptr.is_null() {
    None
  } else {
    Some($rustname(TYPE)::from_raw_owned_unchecked(ptr, true))
  }
}
%typemap(directorin) std::optional<TYPE >, const std::optional<TYPE > & %{ $input = $1 ? (void *)new TYPE(*$1) : 0; %}
%typemap(rustdirectorin) std::optional<TYPE >, const std::optional<TYPE > & {
  if $iminput.is_null() {
    None
  } else {
    Some(unsafe { $rustname(TYPE)::from_raw_owned_unchecked($iminput, true) })
  }
}
%enddef

/* %optional_value(TYPE, RUSTTYPE) maps std::optional of a primitive TYPE to Option<RUSTTYPE>, where RUSTTYPE is the Rust
 * type with the same representation, such as %optional_value(double, f64). */
%define %optional_value(TYPE, RUSTTYPE)
%naturalvar std::optional<TYPE >;
%template() std::optional<TYPE >;
%typemap(ctype) std::optional<TYPE >, const std::optional<TYPE > & "void *"
%typemap(imtype, out="*mut c_void") std::optional<TYPE >, const std::optional<TYPE > & "*mut c_void"
%typemap(rusttype) std::optional<TYPE >, const std::optional<TYPE > & "Option<RUSTTYPE>"
%typemap(in) std::optional<TYPE > %{
  if ($input)
    $1 = *(TYPE *)$input;
  else
    $1 = std::nullopt;
%}
%typemap(in) const std::optional<TYPE > & (std::optional<TYPE > temp) %{
  if ($input)
    temp = *(TYPE *)$input;
  $1 = &temp;
%}
%typemap(out) std::optional<TYPE > %{
  {
    std::optional<TYPE > swig_optional_result = $1;
    TYPE *swig_optional_value = 0;
    if (swig_optional_result) {
      swig_optional_value = (TYPE *)malloc(sizeof(TYPE));
      *swig_optional_value = *swig_optional_result;
    }
    $result = swig_optional_value;
  }
%}
%typemap(out) const std::optional<TYPE > & %{
  {
    TYPE *swig_optional_value = 0;
    if (*$1) {
      swig_optional_value = (TYPE *)malloc(sizeof(TYPE));
      *swig_optional_value = **$1;
    }
    $result = swig_optional_value;
  }
%}
%typemap(rustin) std::optional<TYPE >, const std::optional<TYPE > & "$rustinput.as_ref().map_or(std::ptr::null_mut(), |value| value as *const RUSTTYPE as *mut c_void)"
%typemap(rustout) std::optional<TYPE >, const std::optional<TYPE > & {
  let ptr = $imcall;
  if ptr.is_null() {
    None
  } else {
    let value = std::ptr::read(ptr as *const RUSTTYPE);
    Rust_string_free_raw(ptr as *mut c_char);
    Some(value)
  }
}
%typemap(directorin) std::optional<TYPE >, const std::optional<TYPE > & %{ $input = $1 ? (void *)&*$1 : 0; %}
%typemap(rustdirectorin) std::optional<TYPE >, const std::optional<TYPE > & {
  if $iminput.is_null() {
    None
  } else {
    Some(unsafe { std::ptr::read($iminput as *const RUSTTYPE) })
  }
}
%enddef

/* %optional_enum(TYPE) maps std::optional of an enum TYPE to an Option of the generated Rust enum. */
%define %optional_enum(TYPE...)
%naturalvar std::optional<TYPE >;
%template() std::optional<TYPE >;
%typemap(ctype) std::optional<TYPE >, const std::optional<TYPE > & "void *"
%typemap(imtype, out="*mut c_void") std::optional<TYPE >, const std::optional<TYPE > & "*mut c_void"
%typemap(rusttype) std::optional<TYPE >, const std::optional<TYPE > & "Option<$rustname(TYPE)>"
%typemap(in) std::optional<TYPE > %{
  if ($input)
    $1 = (TYPE)*(int *)$input;
  else
    $1 = std::nullopt;
%}
%typemap(in) const std::optional<TYPE > & (std::optional<TYPE > temp) %{
  if ($input)
    temp = (TYPE)*(int *)$input;
  $1 = &temp;
%}
%typemap(out) std::optional<TYPE > %{
  {
    std::optional<TYPE > swig_optional_result = $1;
    int *swig_optional_value = 0;
    if (swig_optional_result) {
      swig_optional_value = (int *)malloc(sizeof(int));
      *swig_optional_value = (int)*swig_optional_result;
    }
    $result = swig_optional_value;
  }
%}
%typemap(out) const std::optional<TYPE > & %{
  {
    int *swig_optional_value = 0;
    if (*$1) {
      swig_optional_value = (int *)malloc(sizeof(int));
      *swig_optional_value = (int)**$1;
    }
    $result = swig_optional_value;
  }
%}
%typemap(rustin, pre="let $rustinput_value: Option<c_int> = $rustinput.map(|value| value.value());") std::optional<TYPE >, const std::optional<TYPE > & "$rustinput_value.as_ref().map_or(std::ptr::null_mut(), |value| value as *const c_int as *mut c_void)"
%typemap(rustout) std::optional<TYPE >, const std::optional<TYPE > & {
  let ptr = $imcall;
  if ptr.is_null() {
    None
  } else {
    let value = std::ptr::read(ptr as *const c_int);
    Rust_string_free_raw(ptr as *mut c_char);
    Some($rustname(TYPE)::from_i32(value).expect("invalid enum value"))
  }
}
%typemap(directorin) std::optional<TYPE >, const std::optional<TYPE > & %{
  $input = 0;
  if ($1) {
    int *swig_optional_value = (int *)malloc(sizeof(int));
    *swig_optional_value = (int)*$1;
    $input = swig_optional_value;
  }
%}
%typemap(rustdirectorin) std::optional<TYPE >, const std::optional<TYPE > & {
  if $iminput.is_null() {
    None
  } else {
    let value = unsafe { std::ptr::read($iminput as *const c_int) };
    unsafe { Rust_string_free_raw($iminput as *mut c_char) };
    Some($rustname(TYPE)::from_i32(value).expect("invalid enum value"))
  }
}
%enddef

/* std::optional<std::string> maps to Option<String> */
%naturalvar std::optional<std::string>;
%template() std::optional<std::string>;
%typemap(ctype, out="char *") std::optional<std::string>, const std::optional<std::string> & "const char *"
%typemap(imtype, out="*mut c_char") std::optional<std::string>, const std::optional<std::string> & "*const c_char"
%typemap(rusttype) std::optional<std::string>, const std::optional<std::string> & "Option<String>"
%typemap(in) std::optional<std::string> %{
  if ($input)
    $1 = std::string($input);
  else
    $1 = std::nullopt;
%}
%typemap(in) const std::optional<std::string> & (std::optional<std::string> temp) %{
  if ($input)
    temp = std::string($input);
  $1 = &temp;
%}
%typemap(out) std::optional<std::string> %{
  {
    std::optional<std::string> swig_optional_result = $1;
    $result = swig_optional_result ? SWIG_RustStringCopy(swig_optional_result->c_str()) : 0;
  }
%}
%typemap(out) const std::optional<std::string> & %{ $result = *$1 ? SWIG_RustStringCopy((*$1)->c_str()) : 0; %}
%typemap(rustin, pre="let $rustinput_cstr = $rustinput.map(|value| std::ffi::CString::new(value).expect(\"string contains interior nul byte\"));") std::optional<std::string>, const std::optional<std::string> & "$rustinput_cstr.as_ref().map_or(std::ptr::null_mut(), |value| value.as_ptr() as *mut c_char)"
%typemap(directorin) std::optional<std::string>, const std::optional<std::string> & %{ $input = $1 ? (char *)$1->c_str() : 0; %}
%typemap(rustdirectorin) std::optional<std::string>, const std::optional<std::string> & {
  if $iminput.is_null() {
    None
  } else {
    Some(unsafe { std::ffi::CStr::from_ptr($iminput).to_string_lossy().into_owned() })
  }
}
%typemap(rustout) std::optional<std::string>, const std::optional<std::string> & {
  let ptr = $imcall;
  if ptr.is_null() {
    None
  } else {
    let value = std::ffi::CStr::from_ptr(ptr).to_string_lossy().into_owned();
    Rust_string_free_raw(ptr);
    Some(value)
  }
}

%optional_value(bool, bool)
%optional_value(signed char, i8)
%optional_value(unsigned char, u8)
%optional_value(short, i16)
%optional_value(unsigned short, u16)
%optional_value(int, i32)
%optional_value(unsigned int, u32)
%optional_value(long long, i64)
%optional_value(unsigned long long, u64)
%optional_value(float, f32)
%optional_value(double, f64)
