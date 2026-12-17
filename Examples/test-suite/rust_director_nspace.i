%module(directors="1") rust_director_nspace

%nspace;
%feature("director") outer::NamespacedReceiver;
%feature("director") other::NamespacedReceiver;

%inline %{

namespace outer {

class NamespacedReceiver {
public:
  NamespacedReceiver() {
  }
  virtual ~NamespacedReceiver() {
  }
  virtual int receive(int value) {
    return value;
  }
  int call_receive(int value) {
    return receive(value);
  }
};

}

// Same names in another namespace
namespace other {

enum Kind { KindOne = 1 };

class NamespacedReceiver {
public:
  virtual ~NamespacedReceiver() {
  }
  virtual int receive(int value) {
    return -value;
  }
  int call_receive(int value) {
    return receive(value);
  }
  int kind_value(Kind kind) {
    return kind;
  }
};

}

namespace outer {

enum Kind { KindTwo = 2 };

inline int other_kind_value(other::NamespacedReceiver &receiver, other::Kind kind, Kind own_kind) {
  return receiver.kind_value(kind) + own_kind;
}

}

%}
