exec("swigtest.start", -1);

t = make_int_double(3, 4.5);
checkequal(sum_pair_values(t), 7.5, "sum_pair_values");

t5 = pass_tuples(make_int_double(1, 2.5), make_int_double(10, 20.0));
checkequal(sum_pair_values(t5), 33.5, "pass_tuples");

exec("swigtest.quit", -1);
