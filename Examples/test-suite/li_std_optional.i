%module li_std_optional

#if defined(SWIGC) || defined(SWIGCSHARP) || defined(SWIGD) || defined(SWIGGO) || defined(SWIGGUILE) || defined(SWIGJAVA) || defined(SWIGJAVASCRIPT) || defined(SWIGLUA) || defined(SWIGOCAML) || defined(SWIGOCTAVE) || defined(SWIGPERL) || defined(SWIGPHP) || defined(SWIGPYTHON) || defined(SWIGR) || defined(SWIGRUBY) || defined(SWIGSCILAB) || defined(SWIGTCL)

%include <std_optional.i>

%template(OptionalInt) std::optional<int>;
%template(OptionalDouble) std::optional<double>;

%inline %{

  std::optional<int> make_optional(int val) {
    return std::optional<int>(val);
  }

  std::optional<int> make_empty_optional() {
    return std::optional<int>();
  }

  int optional_value_or(std::optional<int> opt, int fallback) {
    return opt.value_or(fallback);
  }

  double optional_passthrough(std::optional<int> by_val,
                              const std::optional<double>& by_const_ref) {
    double result = 0.0;
    if (by_val.has_value()) result += by_val.value();
    if (by_const_ref.has_value()) result += by_const_ref.value();
    return result;
  }
%}

#endif
