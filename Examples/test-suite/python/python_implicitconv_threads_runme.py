import threading
from swig_test_utils import swig_check
import python_implicitconv_threads

# An implicit conversion and the explicit constructor without other threads
swig_check(python_implicitconv_threads.num_value(5), 5)
swig_check(python_implicitconv_threads.Num("x").v, -1)

converting = threading.Event()
release = threading.Event()

# Holds the thread converting 6 inside the implicit conversion until release is set
def hook(v):
    if v == 6:
        converting.set()
        release.wait(60)

python_implicitconv_threads.set_constructor_hook(hook)
results = []
# The other thread passes 6 to num_value(), which converts it to Num implicitly and so calls the hook
thread = threading.Thread(target=lambda: results.append(python_implicitconv_threads.num_value(6)))
thread.start()
swig_check(converting.wait(60), True)
try:
    # The other thread is converting 6 to Num by calling the Num class
    # Neither the explicit constructor nor an implicit conversion may fail in this thread meanwhile
    swig_check(python_implicitconv_threads.Num("y").v, -1)
    swig_check(python_implicitconv_threads.num_value(7), 7)
finally:
    release.set()
    thread.join()
python_implicitconv_threads.set_constructor_hook(None)
# The implicit conversion in the other thread completed once released
swig_check(results, [6])
