/* -----------------------------------------------------------------------------
 * std_optional.i
 *
 * SWIG library file for std::optional
 *
 * A std::optional<T> for an arithmetic T is mapped to a C# nullable value type
 * (such as int? for std::optional<int>), with null representing an empty optional.
 * ----------------------------------------------------------------------------- */

%include <std/std_optional.i>

%define %swig_optional_csharp_primitive(TYPE...)
  %typemap(cstype) std::optional< TYPE >, std::optional< TYPE > const & "$typemap(cstype, TYPE)?"
  %typemap(ctype) std::optional< TYPE >, std::optional< TYPE > const & "void *"
  %typemap(imtype) std::optional< TYPE >, std::optional< TYPE > const & "global::System.IntPtr"

  %typemap(csin,
           pre="    global::System.IntPtr opt_$csinput = global::System.IntPtr.Zero;\n    if ($csinput.HasValue) {\n      opt_$csinput = global::System.Runtime.InteropServices.Marshal.AllocHGlobal(global::System.Runtime.InteropServices.Marshal.SizeOf(typeof($typemap(cstype, TYPE))));\n      global::System.Runtime.InteropServices.Marshal.StructureToPtr($csinput.Value, opt_$csinput, false);\n    }",
           post="\n    if (opt_$csinput != global::System.IntPtr.Zero) {\n      global::System.Runtime.InteropServices.Marshal.FreeHGlobal(opt_$csinput);\n    }"
           ) std::optional< TYPE >, std::optional< TYPE > const & "opt_$csinput"

  %typemap(csout, excode=SWIGEXCODE) std::optional< TYPE >, std::optional< TYPE > const & {
    global::System.IntPtr ptr = $imcall;$excode
    return (ptr != global::System.IntPtr.Zero) ? ($typemap(cstype, TYPE)?)global::System.Runtime.InteropServices.Marshal.PtrToStructure(ptr, typeof($typemap(cstype, TYPE))) : null;
  }

  %typemap(in) std::optional< TYPE > %{
    if ($input != nullptr) {
      $1 = std::optional< TYPE >(*static_cast< TYPE * >($input));
    } else {
      $1 = std::nullopt;
    }
  %}
  %typemap(in) std::optional< TYPE > const & (std::optional< TYPE > var) %{
    $1 = &var;
    var = ($input != nullptr) ? std::optional< TYPE >(*static_cast< TYPE * >($input)) : std::nullopt;
  %}

  %typemap(out) std::optional< TYPE > %{
    static TYPE $1_static_val;
    if ($1.has_value()) {
      $1_static_val = $1.value();
      $result = &$1_static_val;
    } else {
      $result = nullptr;
    }
  %}
  %typemap(out) std::optional< TYPE > const & %{
    if ($1->has_value()) {
      $result = const_cast< TYPE * >(&$1->value());
    } else {
      $result = nullptr;
    }
  %}
%enddef

%swig_optional_csharp_primitive(bool)
%swig_optional_csharp_primitive(signed char)
%swig_optional_csharp_primitive(unsigned char)
%swig_optional_csharp_primitive(short)
%swig_optional_csharp_primitive(unsigned short)
%swig_optional_csharp_primitive(int)
%swig_optional_csharp_primitive(unsigned int)
%swig_optional_csharp_primitive(long)
%swig_optional_csharp_primitive(unsigned long)
%swig_optional_csharp_primitive(long long)
%swig_optional_csharp_primitive(unsigned long long)
%swig_optional_csharp_primitive(float)
%swig_optional_csharp_primitive(double)
