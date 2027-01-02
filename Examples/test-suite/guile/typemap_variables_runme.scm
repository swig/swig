(dynamic-call "scm_init_typemap_variables_module" (dynamic-link "./libtypemap_variables"))

(define a (new-StructA))
(define b (new-StructB))

(StructA-member-set a 42)
(if (not (StructA-member-has-expected-value a))
    (error "StructA member_has_expected_value failed"))
(StructB-member-set b 99)
(if (not (StructB-member-has-expected-value b))
    (error "StructB member_has_expected_value failed"))
