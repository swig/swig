module li_std_optional_runme;

import std.exception;
import li_std_optional.li_std_optional;

void main() {
  enforce(optional_value_or(make_optional(10), 99) == 10, "value test failed");
  enforce(optional_value_or(make_empty_optional(), 99) == 99, "empty test failed");
}
