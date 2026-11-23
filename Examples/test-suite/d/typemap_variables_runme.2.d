module typemap_variables_runme;

import typemap_variables.typemap_variables;
import typemap_variables.StructA;
import typemap_variables.StructB;

void main() {
  auto a = new StructA();
  auto b = new StructB();

  a.member = 42;
  if (!a.member_has_expected_value())
    throw new Exception("StructA member_has_expected_value failed");
  b.member = 99;
  if (!b.member_has_expected_value())
    throw new Exception("StructB member_has_expected_value failed");
}
