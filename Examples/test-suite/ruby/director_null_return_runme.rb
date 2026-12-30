#!/usr/bin/env ruby

require 'swig_assert'

require 'director_null_return'

class NoOverride < Director_null_return::NullReturnBase
  # get_pointer is the C++ base class implementation, called via the director
end

class ReturnsNil < Director_null_return::NullReturnBase
  def get_pointer
    nil
  end
end

swig_assert(Director_null_return.is_null_via_director(Director_null_return::NullReturnBase.new))
swig_assert(Director_null_return.is_null_via_director(NoOverride.new))
swig_assert(Director_null_return.is_null_via_director(ReturnsNil.new))
