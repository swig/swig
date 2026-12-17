/* -----------------------------------------------------------------------------
 * exception.swg
 *
 * Defines SWIG_exception(code, msg) and the SWIG_exception fragment with any support code that it needs.
 * SWIG_exception raises the target language error for a SWIG error code and leaves the wrapper function.
 * Included by swigcommon.swg.
 * ----------------------------------------------------------------------------- */

/* Map a SWIG error code to the C++ exception type name that the Rust RustExceptionKind is created from */
%fragment("SWIG_RustException", "header") %{
SWIGINTERN void SWIG_RustException(int code, const char *msg) {
  const char *kind;
  switch (code) {
  case SWIG_ValueError:
  case SWIG_NullReferenceError:
    kind = "std::invalid_argument";
    break;
  case SWIG_IndexError:
    kind = "std::out_of_range";
    break;
  case SWIG_OverflowError:
    kind = "std::overflow_error";
    break;
  case SWIG_DivisionByZero:
    kind = "std::domain_error";
    break;
  case SWIG_TypeError:
    kind = "std::bad_cast";
    break;
  case SWIG_MemoryError:
    kind = "std::bad_alloc";
    break;
  default:
    kind = "std::runtime_error";
    break;
  }
  SWIG_RustSetPendingException(kind, msg);
}
%}

/* Raise the error for a SWIG error code and leave the wrapper */
#define SWIG_exception(code, msg) { SWIG_RustException(code, msg); return $null; }
%fragment("SWIG_exception", "header", fragment="SWIG_RustException") {}
