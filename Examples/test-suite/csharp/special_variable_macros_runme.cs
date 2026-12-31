using System;
using special_variable_macrosNamespace;

public class runme {
  static void Main() {
    Name name = new Name();
    if (special_variable_macros.testFred(name) != "none")
      throw new Exception("test failed");
    if (special_variable_macros.testJack(name) != "$specialname")
      throw new Exception("test failed");
    if (special_variable_macros.testJill(name) != "jilly")
      throw new Exception("test failed");
    if (special_variable_macros.accessed_fallbackkw != 0)
      throw new Exception("precondition failed");
    if (special_variable_macros.testJane(name) != "$specialname")
      throw new Exception("test failed");
    if (special_variable_macros.accessed_fallbackkw != 1)
      throw new Exception("postcondition failed");
    if (special_variable_macros.testMary(name) != "SWIGTYPE_p_NameWrap")
      throw new Exception("test failed");
    if (special_variable_macros.testJames(name) != "SWIGTYPE_Name")
      throw new Exception("test failed");
    if (special_variable_macros.testJim(name) != "multiname num")
      throw new Exception("test failed");
    if (special_variable_macros.testJohn(new PairIntBool(10, false)) != 123)
      throw new Exception("test failed");
    BoxPairIntBool box = new BoxPairIntBool();
    box.content = new PairIntBool(10, false);
    PairIntBool[] contents = box.asArray();
    if (contents.Length != 1 || contents[0].first != 10)
      throw new Exception("test failed");
    NewName newName = NewName.factory("factoryname");
    name = newName.getStoredName();
    if (special_variable_macros.makeStringInt("stringint", 999) != "stringint")
      throw new Exception("test failed");
    if (special_variable_macros.provideStringInt(999) != "1000")
      throw new Exception("test failed");
    if (special_variable_macros.shortFunction(1, 1) != (200*2 + 200*3))
      throw new Exception("test failed");
  }
}
