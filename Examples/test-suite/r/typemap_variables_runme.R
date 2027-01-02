dyn.load(paste("typemap_variables", .Platform$dynlib.ext, sep=""))
source("typemap_variables.R")

a = StructA()
b = StructB()

StructA_member_set(a, 42)
if (!StructA_member_has_expected_value(a)) stop("StructA member_has_expected_value failed")
StructB_member_set(b, 99)
if (!StructB_member_has_expected_value(b)) stop("StructB member_has_expected_value failed")
