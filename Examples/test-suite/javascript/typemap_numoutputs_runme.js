var typemap_numoutputs = require("typemap_numoutputs");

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

function check_throws(fn, name) {
  try {
    fn();
  } catch (e) {
    return;
  }
  throw new Error("Expected an exception from " + name);
}

// An out typemap with numoutputs=0 does not contribute a returned value, so only the
// argout values are returned and a single argout value is not wrapped in an array.
check(typemap_numoutputs.suppressed_two(0), [11, 12]);
check(typemap_numoutputs.suppressed_one(0), 11);
check(typemap_numoutputs.suppressed_none(0), undefined);

check_throws(function() { typemap_numoutputs.suppressed_two(1); }, "suppressed_two(1)");
check_throws(function() { typemap_numoutputs.suppressed_none(1); }, "suppressed_none(1)");

// A user defined out typemap for void does not stop the return being void, so a single argout
// value is returned on its own rather than appended to the undefined the out typemap sets.
check(typemap_numoutputs.user_void_out(), 11);
check(typemap_numoutputs.user_void_out_two(), [11, 12]);

// A non-void out typemap without numoutputs=0 that returns undefined still contributes to the result.
check(typemap_numoutputs.void_maker_none(), undefined);
check(typemap_numoutputs.void_maker_one(), [undefined, 11]);
check(typemap_numoutputs.void_maker_two(), [undefined, 11, 12]);
