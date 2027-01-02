#include "typemap_variables_wrap.h"

int main(int argc, const char *argv[]) {
    typemap_variables_StructA* a = typemap_variables_StructA_new();
    typemap_variables_StructB* b = typemap_variables_StructB_new();

    typemap_variables_StructA_member_set(a, 42);
    if (!typemap_variables_StructA_member_has_expected_value(a))
        return 1;
    typemap_variables_StructB_member_set(b, 99);
    if (!typemap_variables_StructB_member_has_expected_value(b))
        return 1;

    typemap_variables_StructA_delete(a);
    typemap_variables_StructB_delete(b);
    return 0;
}
