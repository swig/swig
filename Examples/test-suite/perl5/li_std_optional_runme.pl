use strict;
use warnings;
use Test::More tests => 4;
BEGIN { use_ok('li_std_optional') }
require_ok('li_std_optional');

is(li_std_optional::optional_value_or(li_std_optional::make_optional(10), 99), 10, "with value");
is(li_std_optional::optional_value_or(li_std_optional::make_empty_optional(), 99), 99, "empty");
