#include "li_std_tuple/li_std_tuple_wrap.h"
#include <assert.h>

int main() {
  li_std_tuple_IntDoubleTuple *t = li_std_tuple_make_int_double(3, 4.5);
  assert(li_std_tuple_sum_pair_values(t) == 7.5);

  li_std_tuple_IntDoubleTuple *t2 = li_std_tuple_make_int_double(1, 2.5);
  li_std_tuple_IntDoubleTuple *t3 = li_std_tuple_make_int_double(10, 20.0);
  li_std_tuple_IntDoubleTuple *t4 = li_std_tuple_pass_tuples(t2, t3);
  assert(li_std_tuple_sum_pair_values(t4) == 33.5);

  li_std_tuple_IntDoubleTuple_delete(t);
  li_std_tuple_IntDoubleTuple_delete(t2);
  li_std_tuple_IntDoubleTuple_delete(t3);
  li_std_tuple_IntDoubleTuple_delete(t4);
  return 0;
}
