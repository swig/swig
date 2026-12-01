use strict;
use warnings;
use Test::More tests => 4;
BEGIN { use_ok('director_void_loop') }
require_ok('director_void_loop');

{
  package MyCallback;
  use base 'director_void_loop::Callback';
  our $count = 0;
  sub run {
    ++$count;
  }
}

{
  my $caller = director_void_loop::Caller->new();
  isa_ok($caller, 'director_void_loop::Caller');
  my $cb = MyCallback->new();
  $caller->setCallback($cb);
  $caller->call(2000);
  is($MyCallback::count, 2000, '2000 void director calls');
}
