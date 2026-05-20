module li_std_tuple_runme;

import std.exception;
import li_std_tuple.li_std_tuple;

void main() {
  auto t = make_int_double(3, 4.5);
  enforce(sum_pair_values(t) == 7.5, "sum_pair_values test failed");

  auto t5 = pass_tuples(make_int_double(1, 2.5), make_int_double(10, 20.0));
  enforce(sum_pair_values(t5) == 33.5, "pass_tuples test failed");
}
