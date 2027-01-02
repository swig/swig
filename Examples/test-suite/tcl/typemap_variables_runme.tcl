if [ catch { load ./typemap_variables[info sharedlibextension] Typemap_variables} err_msg ] {
	puts stderr "Could not load shared object:\n$err_msg"
	exit 1
}

set a [StructA]
set b [StructB]

$a configure -member 42
if {![$a member_has_expected_value]} {
	puts stderr "StructA member_has_expected_value failed"
	exit 1
}
$b configure -member 99
if {![$b member_has_expected_value]} {
	puts stderr "StructB member_has_expected_value failed"
	exit 1
}
