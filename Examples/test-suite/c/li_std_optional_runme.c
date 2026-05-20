#include "li_std_optional/li_std_optional_wrap.h"
#include <assert.h>

int main() {
  li_std_optional_OptionalInt *t = li_std_optional_make_optional(10);
  assert(li_std_optional_optional_value_or(t, 99) == 10);

  li_std_optional_OptionalInt *e = li_std_optional_make_empty_optional();
  assert(li_std_optional_optional_value_or(e, 99) == 99);

  li_std_optional_OptionalDouble *ed = li_std_optional_OptionalDouble_new();
  assert(li_std_optional_optional_passthrough(t, ed) == 10.0);

  li_std_optional_OptionalInt_delete(t);
  li_std_optional_OptionalInt_delete(e);
  li_std_optional_OptionalDouble_delete(ed);
  return 0;
}
