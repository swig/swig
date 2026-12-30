%module cpp11_shared_ptr_inplace_operators

// The inplace operators of a class held by a shared_ptr, which return *this or void

#if defined(SWIGC) || defined(SWIGJAVA) || defined(SWIGCSHARP) || defined(SWIGPYTHON) || defined(SWIGD) || defined(SWIGOCTAVE) || defined(SWIGRUBY) || defined(SWIGR) || defined(SWIGLUA)
#define SHARED_PTR_WRAPPERS_IMPLEMENTED
#endif

#if defined(SHARED_PTR_WRAPPERS_IMPLEMENTED)
%include <std_shared_ptr.i>
%shared_ptr(Amount)
%shared_ptr(DerivedAmount)
#endif

%rename(PlusEqual) operator+=;
%rename(MinusEqual) operator-=;
%rename(MultiplyEqual) operator*=;
%rename(DivideEqual) operator/=;

%{
static int alive = 0;
%}

%inline %{
#include <memory>

int get_alive() {
  return alive;
}

struct Amount {
  int total;
  Amount(int v = 0) : total(v) { ++alive; }
  Amount(const Amount &other) : total(other.total) { ++alive; }
  virtual ~Amount() { --alive; }
  Amount &operator+=(const Amount &o) { total += o.total; return *this; }
  Amount &operator*=(int v) { total *= v; return *this; }
  Amount &operator-=(Amount &o) { return o; }
  void operator/=(int v) { total /= v; }
};

struct DerivedAmount : Amount {
  DerivedAmount(int v = 0) : Amount(v) {}
};

int use_count(const std::shared_ptr<Amount> &amount) {
  return (int)amount.use_count();
}
%}
