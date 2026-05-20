use strict;
use warnings;
use Test::More tests => 5;
BEGIN { use_ok('li_std_tuple') }
require_ok('li_std_tuple');

my $t = li_std_tuple::make_int_double(3, 4.5);
is(li_std_tuple::sum_pair_values($t), 7.5, "sum_pair_values");

my $t5 = li_std_tuple::pass_tuples(li_std_tuple::make_int_double(1, 2.5),
                                   li_std_tuple::make_int_double(10, 20.0));
is(li_std_tuple::sum_pair_values($t5), 33.5, "pass_tuples");
ok(defined $t5, "pass_tuples returns a tuple");
