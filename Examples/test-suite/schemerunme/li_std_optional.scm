(if (not (= (optional-value-or (make-optional 10) 99) 10))
  (error "bad optional-value-or with value"))

(if (not (= (optional-value-or (make-empty-optional) 99) 99))
  (error "bad optional-value-or with empty"))
