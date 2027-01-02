if [catch {load ./li_std_tuple[info sharedlibextension] Li_std_tuple} err_msg] {
  puts stderr "Could not load shared object:\n$err_msg"
}

set t [make_int_double 3 4.5]
if {[sum_pair_values $t] != 7.5} {error "bad sum_pair_values"}

set t5 [pass_tuples [make_int_double 1 2.5] [make_int_double 10 20.0]]
if {[sum_pair_values $t5] != 33.5} {error "bad pass_tuples"}
