exec("swigtest.start", -1);

checkequal(optional_value_or(make_optional(10), 99), 10, "with value");
checkequal(optional_value_or(make_empty_optional(), 99), 99, "empty");

exec("swigtest.quit", -1);
