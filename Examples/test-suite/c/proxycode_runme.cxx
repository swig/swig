#include "proxycode/proxycode_wrap.h"
#include <assert.h>

using namespace proxycode;

int main() {
  Proxy1 p1;
  assert(p1.proxycode1(100) == 101);
  assert(p1.cxxcode1(100) == 110);
  assert(p1.twice(100) == 200);

  Proxy2 p2;
  assert(p2.proxycode2a(100) == 102);
  assert(p2.proxycode2b(100) == 122);
  assert(p2.proxycode2c() == p2.swig_self());
  assert(p2.proxycode2d() == p2.swig_self());

  assert(Proxy3().proxycode3(100) == 103);
  assert(Proxy4().proxycode4(100) == 104);
  assert(Proxy4Nested().proxycode4nested(100) == 144);

  Proxy5a p5a;
  short p5a_result = p5a.proxycode5(100);
  assert(p5a_result == 100);
  int sum = 0;
  for (short value : p5a)
    sum += value;
  assert(sum == 18);

  Proxy5b p5b;
  assert(p5b.proxycode5(100) == 100);
  assert(p5b.proxycode5(100, 100) == 255);
  assert(*p5b.begin() == 5);

  Proxy6 p6;
  assert(p6.proxyUseT(10, 100) == 110);
  assert(p6.name() == "Proxy6");
  return 0;
}
