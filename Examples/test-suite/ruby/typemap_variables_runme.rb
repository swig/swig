require 'swig_assert'
require 'typemap_variables'

include Typemap_variables

a = StructA.new
b = StructB.new

a.member = 42
swig_assert('a.member_has_expected_value()', binding)
b.member = 99
swig_assert('b.member_has_expected_value()', binding)
