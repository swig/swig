#!/usr/bin/perl
use strict;
use warnings;
use Test::More tests => 4;
BEGIN { use_ok('typemap_variables') }
require_ok('typemap_variables');

my $a = typemap_variables::StructA->new();
my $b = typemap_variables::StructB->new();

$a->{member} = 42;
ok($a->member_has_expected_value(), "StructA member_has_expected_value");
$b->{member} = 99;
ok($b->member_has_expected_value(), "StructB member_has_expected_value");
