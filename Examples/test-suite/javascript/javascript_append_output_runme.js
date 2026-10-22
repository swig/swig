var javascript_append_output = require("javascript_append_output");

function check(a, b) {
  const msg = () => `${JSON.stringify(a)} !== ${JSON.stringify(b)}`;
  if (typeof a !== typeof b) {
    throw new Error(msg());
  }
  if (typeof a === "object" && a !== null) {
    if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length) {
      throw new Error(msg());
    }
    for (let i = 0; i < a.length; ++i) {
      check(a[i], b[i]);
    }
  } else if (a !== b) {
    throw new Error(msg());
  }
}

// Getter with argout typemap using %append_output
var f = new javascript_append_output.Foo();
f.x = 42;
check(f.x, [42, 1]);

var b = new javascript_append_output.Bar();
b.err = 99;
check(b.err, 2);

// undefined first output followed by another output
check(javascript_append_output.lookup(0), [undefined, -1]);
check(javascript_append_output.lookup(42), ["found", 42]);
check(javascript_append_output.lookup_one(), undefined);

// Array first output must not be merged with subsequent outputs or mutated in place
var orig = [1, 2, 3];
check(javascript_append_output.array_only(orig), [1, 2, 3]);
check(orig, [1, 2, 3]);

check(javascript_append_output.array_and_int(orig), [[1, 2, 3], 11]);
check(orig, [1, 2, 3]);

check(javascript_append_output.array_and_two_ints(orig), [[1, 2, 3], 11, 12]);
check(orig, [1, 2, 3]);

// Non-void function returning an array with argout parameters
check(javascript_append_output.ret_array_and_int(), [[1, 2, 3], 11]);
check(javascript_append_output.ret_array_and_two_ints(), [[1, 2, 3], 11, 12]);

// Out typemap with numoutputs=0 initializes $result to undefined before argout runs
check(javascript_append_output.check_suppressed_result(), 1);
