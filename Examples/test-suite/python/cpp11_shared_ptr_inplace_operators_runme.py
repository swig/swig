from cpp11_shared_ptr_inplace_operators import *
from swig_test_utils import swig_assert, swig_check


def add_twice(amount):
    amount += Amount(3)
    amount *= 2


def check_same_object(amount_class):
    amount = amount_class(1)
    original = amount
    amount += Amount(2)
    swig_assert(amount is original, "+= did not return the same object")
    swig_check(type(amount), amount_class)
    count = use_count(amount)
    add_twice(amount)
    add_twice(amount)
    swig_check(amount.total, 30)
    amount /= 5
    swig_assert(amount is original, "/= did not return the same object")
    swig_check(amount.total, 6)
    swig_check(use_count(amount), count)


def check_other_object():
    amount = Amount(1)
    other = Amount(7)
    amount -= other
    swig_check(amount.total, 7)


check_same_object(Amount)
check_same_object(DerivedAmount)
check_other_object()
swig_check(get_alive(), 0)
