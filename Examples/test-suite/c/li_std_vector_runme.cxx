#include "li_std_vector/li_std_vector_wrap.h"
#include <assert.h>

using namespace li_std_vector;

int main() {
  int values[2] = {1, 2};
  const int *cp = &values[1];

  // A const reference to a pointer to a builtin type is passed and returned as the pointer
  IntPtrVector ipv;
  ipv.push_back(&values[0]);
  assert(ipv.get(0) == &values[0]);
  ipv.set(0, &values[1]);
  assert(*ipv.get(0) == 2);
  const IntPtrVector &cipv = ipv;
  assert(cipv.get(0) == &values[1]);

  BoolVector bv;
  bv.push_back(true);
  const BoolVector &cbv = bv;
  assert(cbv.get(0));

  IntConstPtrVector icpv;
  icpv.push_back(cp);
  assert(icpv.get(0) == cp);
  assert(*icpv.get(0) == 2);

  IntVector iv;
  for (int n = 0; n < 3; ++n)
    iv.push_back(n % 2);
  assert(iv.size() == 3);
  int sum_modulos = 0;
  for (auto i : iv)
    sum_modulos += i;
  assert(sum_modulos == 1);

  int sum_cbegin = 0;
  for (IntVector::const_iterator it = iv.cbegin(); it != iv.cend(); ++it)
    sum_cbegin += *it;
  assert(sum_cbegin == 1);

  const IntVector empty_iv;
  for (auto i : empty_iv) {
    (void)i;
    assert(false);
  }

  bv.clear();
  for (int n = 0; n < 3; ++n)
    bv.push_back(n % 2 == 0);
  assert(bv.size() == 3);
  int even_count = 0;
  for (auto b : bv) {
    if (b)
      ++even_count;
  }
  assert(even_count == 2);

  StructVector sv;
  sv.push_back(Struct(1.5));
  sv.push_back(Struct(2.5));
  double sum_structs = 0;
  for (const auto &s : sv)
    sum_structs += s.num();
  assert(sum_structs == 4.0);

  // Each element of a vector of pointers is a new wrapper object to delete
  Struct s1(1.0);
  Struct s2(2.0);
  StructPtrVector spv;
  spv.push_back(&s1);
  spv.push_back(&s2);
  double sum_struct_ptrs = 0;
  for (auto sp : spv) {
    sum_struct_ptrs += sp->num();
    delete sp;
  }
  assert(sum_struct_ptrs == 3.0);
  return 0;
}
