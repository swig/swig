if [catch {load ./li_std_optional[info sharedlibextension] Li_std_optional} err_msg] {
  puts stderr "Could not load shared object:\n$err_msg"
}

if {[optional_value_or [make_optional 10] 99] != 10} {error "bad optional_value_or with value"}
if {[optional_value_or [make_empty_optional] 99] != 99} {error "bad optional_value_or with empty"}
