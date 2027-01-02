var li_std_optional = require("li_std_optional");

function check(flag) {
    if (!flag) {
        throw new Error("Check failed");
    }
}

check(li_std_optional.optional_value_or(li_std_optional.make_optional(10), 99) === 10);
check(li_std_optional.optional_value_or(li_std_optional.make_empty_optional(), 99) === 99);
