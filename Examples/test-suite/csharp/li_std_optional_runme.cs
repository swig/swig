using System;
using li_std_optionalNamespace;

public class li_std_optional_runme {

  public static void Main() {
    // Test optional with value and with no value
    int? v = li_std_optional.make_optional(42);
    if (v != 42)
      throw new Exception("make_optional test failed: " + v);

    int? e = li_std_optional.make_empty_optional();
    if (e != null)
      throw new Exception("make_empty_optional test failed: " + e);

    // Test value_or with a value, an empty optional and null
    int r1 = li_std_optional.optional_value_or(li_std_optional.make_optional(10), 99);
    if (r1 != 10)
      throw new Exception("optional_value_or with value test failed: " + r1);

    int r2 = li_std_optional.optional_value_or(li_std_optional.make_empty_optional(), 99);
    if (r2 != 99)
      throw new Exception("optional_value_or with empty test failed: " + r2);

    int r3 = li_std_optional.optional_value_or(null, 99);
    if (r3 != 99)
      throw new Exception("optional_value_or with null test failed: " + r3);

    // Test by-value and const-ref optional arguments
    double r4 = li_std_optional.optional_passthrough(5, 3.5);
    if (r4 != 8.5)
      throw new Exception("optional_passthrough test failed: " + r4);

    double r5 = li_std_optional.optional_passthrough(null, 3.5);
    if (r5 != 3.5)
      throw new Exception("optional_passthrough with null value test failed: " + r5);

    double r6 = li_std_optional.optional_passthrough(5, null);
    if (r6 != 5.0)
      throw new Exception("optional_passthrough with null const ref test failed: " + r6);
  }
}
