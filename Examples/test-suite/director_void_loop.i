%module(directors="1") director_void_loop

%feature("director") Callback;

%inline %{
class Callback {
public:
  virtual ~Callback() {
  }
  virtual void run() {
  }
};

class Caller {
public:
  Caller() : _callback(0) {
  }
  void setCallback(Callback *cb) {
    _callback = cb;
  }
  void call(int n) {
    if (_callback) {
      for (int i = 0; i < n; ++i) {
        _callback->run();
      }
    }
  }
private:
  Callback *_callback;
};
%}
