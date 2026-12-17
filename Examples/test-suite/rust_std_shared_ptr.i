%module(directors="1") rust_std_shared_ptr

%include <std_shared_ptr.i>

%shared_ptr(RustSharedThing)
%shared_ptr(RustSharedDerived)
%feature("director") RustSharedVisitor;

%inline %{
#include <memory>

struct RustSharedThing {
  RustSharedThing() : value(0) {
  }
  RustSharedThing(int value) : value(value) {
  }
  virtual ~RustSharedThing() {
  }
  int get_value() const {
    return value;
  }
  int value;
};

struct RustSharedDerived : RustSharedThing {
  RustSharedDerived(int value) : RustSharedThing(value), extra(value * 2) {
  }
  int extra;
};

struct RustSharedHolder {
  std::shared_ptr<RustSharedThing> thing;
  RustSharedHolder(int value) : thing(new RustSharedThing(value)) {
  }
  RustSharedThing *get_ptr() {
    return thing.get();
  }
  const RustSharedThing &get_ref() const {
    return *thing;
  }
  std::shared_ptr<RustSharedThing> get_shared() const {
    return thing;
  }
};

struct RustSharedVisitor {
  virtual ~RustSharedVisitor() {
  }
  virtual int visit_ref(const RustSharedThing &thing) {
    return thing.value;
  }
  virtual int visit_ptr(RustSharedThing *thing) {
    return thing ? thing->value : -1;
  }
};

int rust_shared_visit(RustSharedVisitor &visitor, int value) {
  RustSharedThing thing(value);
  int result = visitor.visit_ref(thing) + visitor.visit_ptr(&thing) + visitor.visit_ptr(0);
  return result + thing.value;
}

std::shared_ptr<RustSharedThing> rust_make_null_shared_thing() {
  return std::shared_ptr<RustSharedThing>();
}

std::shared_ptr<RustSharedThing> rust_make_shared_thing(int value) {
  return std::shared_ptr<RustSharedThing>(new RustSharedThing(value));
}

int rust_shared_thing_value(std::shared_ptr<RustSharedThing> thing) {
  return thing ? thing->value : -1;
}

void rust_shared_thing_set(std::shared_ptr<RustSharedThing> thing, int value) {
  thing->value = value;
}

long rust_shared_thing_use_count(const std::shared_ptr<RustSharedThing> &thing) {
  return thing.use_count();
}

int rust_shared_thing_value_by_ref(const RustSharedThing &thing) {
  return thing.value;
}

int rust_shared_thing_value_by_ptr(const RustSharedThing *thing) {
  return thing ? thing->value : -1;
}
%}
