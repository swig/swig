var li_std_string = require("li_std_string");

function check(a, b) {
  if (a !== b) {
    throw new Error("Not equal: " + JSON.stringify(a) + " !== " + JSON.stringify(b));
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

// Checking expected use of %typemap(in) std::string {}
li_std_string.test_value("Fee");

// Checking expected result of %typemap(out) std::string {}
check(li_std_string.test_value("Fi"), "Fi");

// Verify type-checking for %typemap(in) std::string {}
check_throws(function() { li_std_string.test_value(0); }, "test_value(0)");

// Checking expected use of %typemap(in) const std::string & {}
li_std_string.test_const_reference("Fo");

// Checking expected result of %typemap(out) const std::string & {}
check(li_std_string.test_const_reference("Fum"), "Fum");

// Verify type-checking for %typemap(in) const std::string & {}
check_throws(function() { li_std_string.test_const_reference(0); }, "test_const_reference(0)");

// Input and output typemaps for pointers and non-const references to std::string are not supported
check_throws(function() { li_std_string.test_pointer("foo"); }, "test_pointer");
check(typeof li_std_string.test_pointer_out() === "string", false);

check_throws(function() { li_std_string.test_const_pointer("bar"); }, "test_const_pointer");
check(typeof li_std_string.test_const_pointer_out() === "string", false);

check_throws(function() { li_std_string.test_reference("foo"); }, "test_reference");
check(typeof li_std_string.test_reference_out() === "string", false);

// Member strings
var myStructure = new li_std_string.Structure();
check(myStructure.MemberString2, "member string 2");
var s = "Hello";
myStructure.MemberString2 = s;
check(myStructure.MemberString2, s);
check(myStructure.ConstMemberString, "const member string");

check(li_std_string.Structure.StaticMemberString2, "static member string 2");
li_std_string.Structure.StaticMemberString2 = s;
check(li_std_string.Structure.StaticMemberString2, s);
check(li_std_string.Structure.ConstStaticMemberString, "const static member string");

// std::string & INPUT, INOUT and OUTPUT typemaps
check(li_std_string.test_reference_input("hello"), "hello");
check(li_std_string.test_reference_inout("hello"), "hellohello");
check(li_std_string.test_reference_output(), "output");

// Empty and NULL strings
check(li_std_string.stdstring_empty(), "");
check(li_std_string.c_empty(), "");
check(li_std_string.c_null(), undefined);
check(li_std_string.get_null(null), undefined);
check(li_std_string.get_null(li_std_string.c_empty()), "non-null");
check(li_std_string.get_null(li_std_string.stdstring_empty()), "non-null");
