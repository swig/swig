clargs <- commandArgs(trailing=TRUE)
source(file.path(clargs[1], "unittest.R"))

dyn.load(paste("li_cmalloc", .Platform$dynlib.ext, sep=""))
source("li_cmalloc.R")
cacheMetaData(1)

p <- malloc_int(40L)
p <- realloc_int(p, 10L)
free_int(p)

p <- calloc_double(1L, 8L)
free_double(p)

# A vector is not a pointer
unittest(grepl("^SWIG:TypeError", error_message(function() free_int(7L))), TRUE)
unittest(grepl("^SWIG:TypeError", error_message(function() free_double(7.5))), TRUE)
unittest(grepl("^SWIG:TypeError", error_message(function() realloc_int(7L, 10L))), TRUE)

q(save="no")
