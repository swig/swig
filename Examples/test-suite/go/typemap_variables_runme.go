package main

import . "swigtests/typemap_variables"

func main() {
	a := NewStructA()
	b := NewStructB()

	a.SetMember(42)
	if !a.Member_has_expected_value() {
		panic("StructA Member_has_expected_value failed")
	}
	b.SetMember(99)
	if !b.Member_has_expected_value() {
		panic("StructB Member_has_expected_value failed")
	}
}
