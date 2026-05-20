clargs <- commandArgs(trailing=TRUE)
source(file.path(clargs[1], "unittest.R"))

dyn.load(paste("li_std_tuple", .Platform$dynlib.ext, sep=""))
source("li_std_tuple.R")
cacheMetaData(1)

t <- make_int_double(3, 4.5)
unittest(sum_pair_values(t), 7.5)

t5 <- pass_tuples(make_int_double(1, 2.5), make_int_double(10, 20.0))
unittest(sum_pair_values(t5), 33.5)
