var li_std_tuple = require("li_std_tuple");

function check(flag) {
    if (!flag) {
        throw new Error("Check failed");
    }
}

let t = li_std_tuple.make_int_double(3, 4.5);
check(li_std_tuple.sum_pair_values(t) === 7.5);

let t5 = li_std_tuple.pass_tuples(li_std_tuple.make_int_double(1, 2.5), li_std_tuple.make_int_double(10, 20.0));
check(li_std_tuple.sum_pair_values(t5) === 33.5);
