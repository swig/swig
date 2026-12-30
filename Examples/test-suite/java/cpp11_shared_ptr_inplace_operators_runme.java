import cpp11_shared_ptr_inplace_operators.*;

public class cpp11_shared_ptr_inplace_operators_runme {
  static {
    try {
      System.loadLibrary("cpp11_shared_ptr_inplace_operators");
    } catch (UnsatisfiedLinkError e) {
      System.err.println("Native code library failed to load. See the chapter on Dynamic Linking Problems in the SWIG Java documentation for help.\n" + e);
      System.exit(1);
    }
  }

  static void check(int actual, int expected) {
    if (actual != expected)
      throw new RuntimeException("Expected " + expected + " but got " + actual);
  }

  public static void main(String argv[]) {
    DerivedAmount amount = new DerivedAmount(1);
    Amount result = amount.PlusEqual(new Amount(2));
    check(result.getTotal(), 3);
    result.MultiplyEqual(4);
    amount.DivideEqual(2);
    check(result.getTotal(), 6);
    check(amount.getTotal(), 6);
    Amount other = new Amount(7);
    check(amount.MinusEqual(other).getTotal(), 7);
    other.delete();
    amount.delete();
    check(cpp11_shared_ptr_inplace_operators.use_count(new Amount(8)), 1);
  }
}
