clargs <- commandArgs(trailing=TRUE)
source(file.path(clargs[1], "unittest.R"))

dyn.load(paste("li_cpointer_cpp", .Platform$dynlib.ext, sep=""))
source("li_cpointer_cpp.R")
cacheMetaData(1)

p <- new_intp()
intp_assign(p, 3L)
unittest(intp_value(p), 3)
delete_intp(p)

p <- copy_intp(5L)
unittest(intp_value(p), 5)
delete_intp(p)

# A vector is not a pointer
unittest(grepl("^SWIG:TypeError", error_message(function() intp_value(7L))), TRUE)
unittest(grepl("^SWIG:TypeError", error_message(function() delete_intp(7L))), TRUE)

p <- doublep()
doublep_assign(p, 3.5)
unittest(doublep_value(p), 3.5)

q(save="no")
