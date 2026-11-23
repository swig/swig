typemap_variables

a = typemap_variables.StructA();
b = typemap_variables.StructB();

a.member = 42;
if (!a.member_has_expected_value())
   error("StructA member_has_expected_value failed");
endif
b.member = 99;
if (!b.member_has_expected_value())
   error("StructB member_has_expected_value failed");
endif
