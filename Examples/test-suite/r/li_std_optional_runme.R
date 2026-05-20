clargs <- commandArgs(trailing=TRUE)
source(file.path(clargs[1], "unittest.R"))

dyn.load(paste("li_std_optional", .Platform$dynlib.ext, sep=""))
source("li_std_optional.R")
cacheMetaData(1)

unittest(optional_value_or(make_optional(10), 99), 10)
unittest(optional_value_or(make_empty_optional(), 99), 99)
