%include <std_common.i>

%{
#if __cplusplus >= 201703L
#include <optional>
#endif
%}

namespace std {
  template <typename T> class optional {
  public:
    typedef T value_type;

#ifdef %swig_optional_typing
    %swig_optional_typing(std::optional<T>)
#endif

    optional();
    optional(const optional& other);
  };
}
