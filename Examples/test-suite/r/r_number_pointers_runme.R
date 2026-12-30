clargs <- commandArgs(trailing=TRUE)
source(file.path(clargs[1], "unittest.R"))

dyn.load(paste("r_number_pointers", .Platform$dynlib.ext, sep=""))
source("r_number_pointers.R")
cacheMetaData(1)

type_error <- function(f) {
  unittest(grepl("^SWIG:TypeError", error_message(f)), TRUE)
}

# A pointer is passed as is
p <- malloc_int(3L)
unittest(read_int(p), 3)
unittest(read_const_int(p), 3)
intp_assign(p, 4L)
unittest(read_int(p), 4)
user_free(p)
unittest(read_int(NULL), -1)
unittest(read_double(static_double()), 2.5)
unittest(read_float(static_float()), 1.5)
unittest(read_size(static_size()), 4)

# A vector is not a pointer
type_error(function() user_free(7L))
type_error(function() delete_intp(7L))
type_error(function() read_int(7L))
type_error(function() read_const_int(7L))
type_error(function() read_double(7.5))
type_error(function() read_int(static_double()))

# Members and global variables keep the pointer
numbers <- Numbers()
p <- copy_intp(5L)
numbers$ints <- p
unittest(numbers$first_int(), 5)
numbers$doubles <- static_double()
unittest(numbers$first_double(), 2.5)
type_error(function() numbers$ints <- c(1L, 2L))
type_error(function() numbers$doubles <- c(1.5, 2.5))
global_ints(p)
unittest(first_global_int(), 5)
type_error(function() global_ints(c(1L, 2L)))

# An array of unknown size takes a vector or a pointer
unittest(sum_int_array(1:3, 3), 6)
unittest(sum_int_array(c(1, 2, 3), 3), 6)
unittest(sum_int_array(p, 1), 5)
unittest(sum_double_array(c(1.5, 2), 2), 3.5)
unittest(sum_double_array(static_double(), 1), 2.5)
type_error(function() sum_int_array(static_double(), 1))

# Overloading
unittest(over_pointer(3L), "int")
unittest(over_pointer(p), "int *")
unittest(over_int_array(3L), "int")
unittest(over_int_array(c(1L, 2L)), "int []")
unittest(over_int_array(p), "int []")
unittest(over_double_array(2.5), "double")
unittest(over_double_array(c(1.5, 2.5)), "double []")
unittest(over_double_array(static_double()), "double []")

# The array typemaps applied to named parameters
unittest(weighted_sum(c(1L, 2L), c(0.5, 0.25), 2), 1)
unittest(weighted_sum(p, static_double(), 1), 12.5)
type_error(function() read_other_int(7L))
delete_intp(p)

# The array typemaps applied to all pointers to numbers
integer_types <- c("schar", "uchar", "short", "sshort", "ushort", "int", "sint", "uint", "long", "slong", "ulong",
                   "llong", "sllong", "ullong", "size", "stdsize", "ptrdiff", "stdptrdiff")
for (type in integer_types) {
  unittest(get(paste("sum_", type, sep=""))(1:3, 3), 6)
  unittest(get(paste("sum_const_", type, sep=""))(1:3, 3), 6)
}
for (type in c("float", "double")) {
  unittest(get(paste("sum_", type, sep=""))(c(1.5, 2), 2), 3.5)
  unittest(get(paste("sum_const_", type, sep=""))(c(1.5, 2), 2), 3.5)
}
unittest(sum_double(static_double(), 1), 2.5)

q(save="no")
