clargs <- commandArgs(trailing=TRUE)
source(file.path(clargs[1], "unittest.R"))

dyn.load(paste("li_carrays", .Platform$dynlib.ext, sep=""))
source("li_carrays.R")
cacheMetaData(1)

a <- new_intArray(5L)
intArray_setitem(a, 2L, 7L)
unittest(intArray_getitem(a, 2L), 7)
delete_intArray(a)

# A vector is not a pointer
unittest(grepl("^SWIG:TypeError", error_message(function() delete_intArray(7L))), TRUE)

q(save="no")
