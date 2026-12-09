import time
from director_thread import Foo


class Derived(Foo):

    def __init__(self):
        Foo.__init__(self)

    def do_foo(self):
        self.val = self.val - 1


d = Derived()
d.run()

# The C++ thread may not have called do_foo() yet on a busy machine, so give it more time
for i in range(100):
    if d.val < 0:
        break
    time.sleep(0.1)

if d.val >= 0:
    raise RuntimeError("d.val: {}".format(d.val))

# The C++ thread calls the Python do_foo(), so these calls must release the GIL while they wait for it
upcall_released = d.waitForDoFooCalls(10)
virtual_call_released = Foo().waitForDoFooCalls(10)

d.stop()

if not upcall_released:
    raise RuntimeError("GIL not released by the upcall to Foo::waitForDoFooCalls()")
if not virtual_call_released:
    raise RuntimeError("GIL not released by the virtual call to Foo::waitForDoFooCalls()")
