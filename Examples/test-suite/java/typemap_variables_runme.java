import typemap_variables.*;

public class typemap_variables_runme {

  static {
    try {
      System.loadLibrary("typemap_variables");
    } catch (UnsatisfiedLinkError e) {
      System.err.println("Native code library failed to load. See the chapter on Dynamic Linking Problems in the SWIG Java documentation for help.\n" + e);
      System.exit(1);
    }
  }

  public static void main(String argv[]) {
    StructA a = new StructA();
    StructB b = new StructB();

    a.setMember(42);
    if (!a.member_has_expected_value())
      throw new RuntimeException("StructA member_has_expected_value failed");
    b.setMember(99);
    if (!b.member_has_expected_value())
      throw new RuntimeException("StructB member_has_expected_value failed");
  }
}
