class PluginBase {
public:
  PluginBase() {
  }
  virtual ~PluginBase() {
  }
  int callSave1(int x) {
    return Save(x);
  }
  int callSave2(int x, int y) {
    return Save(x, y);
  }
protected:
  virtual int Save(int x) {
    return 10 + x;
  }
  virtual int Save(int x, int y) {
    return 100 + x + y;
  }
};
