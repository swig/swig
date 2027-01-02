var typemap_variables = require("typemap_variables");

var a = new typemap_variables.StructA();
var b = new typemap_variables.StructB();

a.member = 42;
if (!a.member_has_expected_value()) {
   throw "StructA member_has_expected_value failed";
}
b.member = 99;
if (!b.member_has_expected_value()) {
   throw "StructB member_has_expected_value failed";
}
