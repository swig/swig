%module proxycode

%warnfilter(SWIGWARN_PARSE_NAMED_NESTED_CLASS) Proxy4::Proxy4Nested;

#if defined(SWIGJAVA) || defined(SWIGCSHARP) || defined(SWIGD)

%{
struct Proxy1 {};
%}
struct Proxy1 {
#ifndef SWIGKOTLIN_SOURCE
%proxycode %{
  public int proxycode1(int i) {
    return i+1;
  }
%}
#else
%proxycode %{
  fun proxycode1(i: Int): Int {
    return i+1;
  }
%}
#endif
};

%proxycode %{
  this should be ignored as it is not in scope of a class
%}

%extend Proxy2 {
#ifndef SWIGKOTLIN_SOURCE
%proxycode %{
  public int proxycode2a(int i) {
    return i+2;
  }
%}
#else
%proxycode %{
  fun proxycode2a(i: Int): Int {
    return i+2;
  }
%}
#endif
}

%extend Proxy2 {
#ifndef SWIGKOTLIN_SOURCE
%proxycode %{
  public int proxycode2b(int i) {
    return i+2;
  }
%}
#else
%proxycode %{
  fun proxycode2b(i: Int): Int {
    return i+2;
  }
%}
#endif
}

%inline %{
struct Proxy2 {};
struct Proxy3 {};
struct Proxy4 {
  struct Proxy4Nested {};
};
%}

%extend Proxy3 {
#ifndef SWIGKOTLIN_SOURCE
%proxycode %{
  public int proxycode3(int i) {
    return i+3;
  }
%}
#else
%proxycode %{
  fun proxycode3(i: Int): Int {
    return i+3;
  }
%}
#endif
}

%extend Proxy4 {
#ifndef SWIGKOTLIN_SOURCE
%proxycode %{
  public int proxycode4(int i) {
    return i+4;
  }
%}
#else
%proxycode %{
  fun proxycode4(i: Int): Int {
    return i+4;
  }
%}
#endif
}
%extend Proxy4::Proxy4Nested {
#ifndef SWIGKOTLIN_SOURCE
%proxycode %{
  public int proxycode4nested(int i) {
    return i+44;
  }
%}
#else
%proxycode %{
  fun proxycode4nested(i: Int): Int {
    return i+44;
  }
%}
#endif
}

%extend TemplateProxy {
#ifndef SWIGKOTLIN_SOURCE
%proxycode %{
  public T proxycode5(T i) {
    return i;
  }
%}
#else
%proxycode %{
  fun proxycode5(i: $typemap(jstype, T)): $typemap(jstype, T) {
    return i;
  }
%}
#endif
}

%extend TemplateProxy<int> {
#ifndef SWIGKOTLIN_SOURCE
%proxycode %{
  public int proxycode5(int i, int j) {
    return i+j+55;
  }
%}
#else
%proxycode %{
  fun proxycode5(i: Int, j: Int): Int {
    return i+j+55;
  }
%}
#endif
}

%inline %{
template <typename T> struct TemplateProxy {};
%}

%template(Proxy5a) TemplateProxy<short>;
%template(Proxy5b) TemplateProxy<int>;

%inline %{
template <typename T> struct TypemapProxy {
  T useT(T t1, T const& t2) {
    return t1+t2;
  }
};
%}

%extend TypemapProxy {
#ifdef SWIGJAVA_SOURCE
%proxycode %{
  public $javaclassname proxyUseT(long t1,  long t2) {
    $typemap(jstype, unsigned int) tt1 = t1;
    $typemap(jstype, unsigned int const&) tt2 = t2;
    long ret = useT(tt1, tt2);
    if (ret != t1+t2)
      throw new RuntimeException("wrong sum");
    return this;
  }
%}
#elif defined SWIGKOTLIN_SOURCE
%proxycode %{
  fun proxyUseT(t1: Long, t2: Long): $javaclassname {
    val tt1: $typemap(jstype, unsigned int) = t1
    val tt2: $typemap(jstype, unsigned int const&) = t2
    val ret: Long = useT(tt1, tt2)
    if (ret != t1 + t2)
      throw RuntimeException("wrong sum")
    return this
  }
%}
#elif defined(SWIGCSHARP)
%proxycode %{
  public $csclassname proxyUseT(uint t1,  uint t2) {
    $typemap(cstype, unsigned int) tt1 = t1;
    $typemap(cstype, unsigned int const&) tt2 = t2;
    uint ret = useT(tt1, tt2);
    if (ret != t1+t2)
      throw new System.Exception("wrong sum");
    return this;
  }
%}
#elif defined(SWIGD)
%proxycode %{
  public $dclassname proxyUseT(uint t1,  uint t2) {
    $typemap(dtype, unsigned int) tt1 = t1;
    $typemap(dtype, unsigned int const&) tt2 = t2;
    uint ret = useT(tt1, tt2);
    if (ret != t1+t2)
      throw new Exception("wrong sum");
    return this;
  }
%}
#else
#error "missing test"
#endif
}

%template(Proxy6) TypemapProxy<unsigned int>;

#elif defined(SWIGC)

%include <std_string.i>

%typemap(cxxcode) Proxy1 %{
  int cxxcode1(int i) { return i + 10; }
%}

%{
struct Proxy1 {
  int twice(int i) { return 2 * i; }
};
%}
struct Proxy1 {
%proxycode %{
  int proxycode1(int i) { return i + 1; }
%}
  int twice(int i);
};

%proxycode %{
  this should be ignored as it is not in scope of a class
%}

%extend Proxy2 {
%proxycode %{
  int proxycode2a(int i) { return i + 2; }
%}
%proxycode %{
  int proxycode2b(int i) { return proxycode2a(i) + 20; }
%}
}

%extend Proxy2 {
%proxycode %{
  $cclassptrname proxycode2c() const { return swig_self(); }
%}
%proxycode %{
  $typemap(ctype, Proxy2 *) proxycode2d() const { return swig_self(); }
%}
}

%feature("flatnested") Proxy4::Proxy4Nested;
%feature("cxxignore") Proxy7;

%inline %{
struct Proxy2 {};
struct Proxy3 {};
struct Proxy4 {
  struct Proxy4Nested {};
};
struct Proxy7 {};
%}

%extend Proxy3 {
%proxycode %{
  int proxycode3(int i) { return i + 3; }
%}
}

%extend Proxy4 {
%proxycode %{
  int proxycode4(int i) { return i + 4; }
%}
}
%extend Proxy4::Proxy4Nested {
%proxycode %{
  int proxycode4nested(int i) { return i + 44; }
%}
}

%extend Proxy7 {
%proxycode %{
  this should be ignored as there is no C++ wrapper class
%}
}

%inline %{
template <typename T> struct TemplateProxy {
  T get(int i) const { return (T)(i + 5); }
};
%}

// The nested class uses the type of get(), which must be declared before it
%extend TemplateProxy {
%proxycode %{
  class Iterator {
    const $cxxclassname *proxy_;
    int pos_;
  public:
    Iterator(const $cxxclassname *proxy, int pos) : proxy_(proxy), pos_(pos) {}
    auto operator*() const -> decltype(proxy_->get(0)) { return proxy_->get(pos_); }
    void operator++() { ++pos_; }
    bool operator!=(const Iterator &other) const { return pos_ != other.pos_; }
  };
  Iterator begin() const { return Iterator(this, 0); }
  Iterator end() const { return Iterator(this, 3); }
%}
%proxycode %{
  T proxycode5(T i) { return i; }
%}
}

%extend TemplateProxy<int> {
%proxycode %{
  int proxycode5(int i, int j) { return i + j + 55; }
%}
}

%template(Proxy5a) TemplateProxy<short>;
%template(Proxy5b) TemplateProxy<int>;

%inline %{
template <typename T> struct TypemapProxy {
  T useT(T t1, T const& t2) {
    return t1+t2;
  }
};
%}

%extend TypemapProxy {
%proxycode %{
  $typemap(ctype, T) proxyUseT($typemap(ctype, T) t1, $typemap(ctype, T const&) t2) { return useT(t1, t2); }
  $typemap(cxxouttype, std::string) name() const { return "$cxxclassname"; }
%}
}

%template(Proxy6) TypemapProxy<unsigned int>;

#endif
