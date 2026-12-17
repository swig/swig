%module rust_ownership

%newobject make_owned_lifetime;

%exception ThrowingDestructor::~ThrowingDestructor {
  try {
    $action
  } catch (std::runtime_error &e) {
    SWIG_exception(SWIG_RuntimeError, e.what());
  }
}

%inline %{

class LifetimeThing {
public:
  LifetimeThing(int value) : value_(value) {
    ++alive_count;
  }
  ~LifetimeThing() {
    --alive_count;
  }
  int value() const {
    return value_;
  }
  void set(int value) {
    value_ = value;
  }
  static int alive() {
    return alive_count;
  }
private:
  int value_;
  static int alive_count;
};

int LifetimeThing::alive_count = 0;

LifetimeThing *global_lifetime() {
  static LifetimeThing global(100);
  return &global;
}

LifetimeThing *make_owned_lifetime(int value) {
  return new LifetimeThing(value);
}

LifetimeThing *maybe_lifetime(int use_global) {
  return use_global ? global_lifetime() : 0;
}

LifetimeThing &lifetime_ref(LifetimeThing &thing) {
  return thing;
}

int lifetime_value(LifetimeThing *thing) {
  return thing ? thing->value() : -1;
}

int const_lifetime_value(const LifetimeThing *thing) {
  return thing ? thing->value() : -1;
}

const LifetimeThing &const_lifetime_ref(const LifetimeThing &thing) {
  return thing;
}

void set_lifetime_value(LifetimeThing &thing, int value) {
  thing.set(value);
}

struct LifetimeHolder {
  LifetimeHolder(int value) : thing(value) {
  }
  LifetimeThing thing;
};

%}

%{
LifetimeThing global_thing(200);
%}
extern LifetimeThing global_thing;

%{
#include <stdexcept>
#if __cplusplus >= 201103L
#define ROWN_THROWING_DESTRUCTOR noexcept(false)
#else
#define ROWN_THROWING_DESTRUCTOR
#endif
class ThrowingDestructor {
public:
  ~ThrowingDestructor() ROWN_THROWING_DESTRUCTOR {
    throw std::runtime_error("destructor failed");
  }
};
%}

class ThrowingDestructor {
public:
  ~ThrowingDestructor();
};
