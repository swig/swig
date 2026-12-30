import gc
import operator

from operator_overload import *
from swig_test_utils import swig_assert, swig_assert_raises, swig_check

# first check all the operators are implemented correctly from pure C++ code
Op.sanity_check()

pop = Op(6)/Op(3)

# test routine:
a=Op()
b=Op(5)
c=Op(b) # copy construct
d=Op(2)
dd=d # assignment operator

# test equality
if not a!=b:
  raise RuntimeError("a!=b")
if not b==c:
  raise RuntimeError("b==c")
if not a!=d:
  raise RuntimeError("a!=d")
if not d==dd:
  raise RuntimeError("d==dd")

# test <
if not a<b:
  raise RuntimeError("a<b")
if not a<=b:
  raise RuntimeError("a<=b")
if not b<=c:
  raise RuntimeError("b<=c")
if not b>=c:
  raise RuntimeError("b>=c")
if not b>d:
  raise RuntimeError("b>d")
if not b>=d:
  raise RuntimeError("b>=d")

# test +=
e=Op(3)
e+=d
if not e==b:
  raise RuntimeError("e==b (%s==%s)" % (e.i, b.i))
e-=c
if not e==a:
  raise RuntimeError("e==a")
e=Op(1)
e*=b
if not e==c:
  raise RuntimeError("e==c")
e/=d
if not e==d:
  raise RuntimeError("e==d")
e%=c;
if not e==d:
  raise RuntimeError("e==d")
e|=b
swig_check(e.i, 7)
e&=b
swig_check(e.i, 5)
e^=d
swig_check(e.i, 7)
e<<=d
swig_check(e.i, 28)
e>>=d
swig_check(e.i, 7)

# test +
f=Op(1)
g=Op(1)
if not f+g==Op(2):
  raise RuntimeError("f+g==Op(2)")
if not f-g==Op(0):
  raise RuntimeError("f-g==Op(0)")
if not f*g==Op(1):
  raise RuntimeError("f*g==Op(1)")
if not f/g==Op(1):
  raise RuntimeError("f/g==Op(1)")
if not f%g==Op(0):
  raise RuntimeError("f%g==Op(0)")

# test unary operators
if not -a==a:
  raise RuntimeError("-a==a")
if not -b==Op(-5):
  raise RuntimeError("-b==Op(-5)")

# test functors
if not b()==5:
  raise RuntimeError("functor")
if not b(1)==6:
  raise RuntimeError("functor")
if not b(1, 2)==8:
  raise RuntimeError("functor")


# The inplace operators returning *this or void must return the Python object they are called on
def add_one(op):
    op += type(op)(1)


def check_inplace_operators(op_class, derived_class):
    operators = [
        (operator.iadd, 23),
        (operator.isub, 17),
        (operator.imul, 60),
        (operator.itruediv, 6),
        (operator.imod, 2),
        (operator.iand, 0),
        (operator.ior, 23),
        (operator.ixor, 23),
        (operator.ilshift, 160),
        (operator.irshift, 2),
    ]
    for inplace_operator, expected in operators:
        op = op_class(20)
        result = inplace_operator(op, op_class(3))
        swig_assert(result is op, inplace_operator.__name__ + " did not return the same object")
        swig_check(op.thisown, True)
        swig_check(op.i, expected)

    # The parameter of the function is the last reference to the result of the operator
    op = op_class(1)
    add_one(op)
    add_one(op)
    swig_check(op.i, 3)

    # An operator inherited from the base class does not change the type of the object
    derived = derived_class(1)
    derived += op_class(2)
    swig_check(type(derived), derived_class)
    swig_check(derived.i, 3)

    # The object is still owned after the operator fails
    with swig_assert_raises(TypeError):
        op += "x"
    swig_check(op.thisown, True)


def check_not_owned():
    holder = OpHolder()
    op = holder.getOp()
    op += Op(5)
    swig_check(op.thisown, False)
    del op
    swig_check(holder.getOp().i, 5)


def check_unusual():
    first = OpUnusual(1)
    result = first
    result += OpUnusual(2)
    swig_check(result.i, 3)
    swig_check(result.thisown, True)
    swig_check(first.i, 1)

    result = first
    other = OpUnusual(7)
    result -= other
    swig_check(result.i, 7)
    swig_check(result.thisown, False)
    swig_check(first.thisown, True)


alive_count = get_alive_count()
check_inplace_operators(Op, OpDerived)
check_inplace_operators(OpVoid, OpVoidDerived)
check_not_owned()
check_unusual()
gc.collect()  # the traceback of the failed operator refers to some of the objects
swig_check(get_alive_count(), alive_count)
