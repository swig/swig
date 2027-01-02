var li_typemaps = require("li_typemaps");

function check(a, b) {
  if (a !== b) {
    throw new Error("Not equal: " + a + " " + b)
  }
}

function check_array(a, b) {
  if (a.length != b.length)
    throw new Error("Array length mismatch " + a.length + " " + b.length)
  if (!a.every(function(element, index) { return element === b[index]; }))
    throw new Error("Arrays don't match a:" + a + " b:" + b)
}

// Check int INPUT, OUTPUT, INOUT typemaps
check(li_typemaps.in_int(7), 7)
check(li_typemaps.inr_int(7), 7)
check(li_typemaps.out_int(7), 7)
check(li_typemaps.outr_int(7), 7)
check(li_typemaps.inout_int(7), 7)
check(li_typemaps.inoutr_int(7), 7)

// Check double INPUT typemaps
check(li_typemaps.in_double(22.22), 22.22)
check(li_typemaps.inr_double(22.22), 22.22)

// Check double OUTPUT typemaps
check(li_typemaps.out_double(22.22), 22.22);
check(li_typemaps.outr_double(22.22), 22.22);

// Check double INOUT typemaps
check(li_typemaps.inout_double(22.22), 22.22);
check(li_typemaps.inoutr_double(22.22), 22.22);

// check long long
check(li_typemaps.in_ulonglong(20), 20)
check(li_typemaps.inr_ulonglong(20), 20)
check(li_typemaps.out_ulonglong(20), 20);
check(li_typemaps.outr_ulonglong(20), 20);
check(li_typemaps.inout_ulonglong(20), 20);
check(li_typemaps.inoutr_ulonglong(20), 20);

// check bools
check(li_typemaps.in_bool(true), true)
check(li_typemaps.inr_bool(false), false)
check(li_typemaps.out_bool(true), true);
check(li_typemaps.outr_bool(false), false);
check(li_typemaps.inout_bool(true), true);
check(li_typemaps.inoutr_bool(false), false);

// the others
check_array(li_typemaps.inoutr_int2(1,2), [1, 2])

// Two parameters using the same typemap
check(li_typemaps.in_int_multi(3, 4), 7)
check_array(li_typemaps.out_int_multi(5, 6), [5, 6])
check_array(li_typemaps.inout_int_multi(7, 8), [14, 24])

fi = li_typemaps.out_foo(10)
check(fi[0].a, 10)
check(fi[1], 20)
check(fi[2], 30)

// A reference cannot be bound to a null pointer, so null is rejected rather than dereferenced in the call
function check_throws(fn, name) {
  try {
    fn()
  } catch (e) {
    return
  }
  throw new Error("Expected an exception from " + name)
}

check_throws(function() { li_typemaps.inr_int(null) }, "inr_int")
check_throws(function() { li_typemaps.inoutr_int(null) }, "inoutr_int")

// Pointer INPUT and INOUT typemaps accept null
check(li_typemaps.in_int_null(null), true)
check(li_typemaps.in_int_null(5), false)
check(li_typemaps.inout_int_null(null), null)
check(li_typemaps.inout_int_null(5), 6)
