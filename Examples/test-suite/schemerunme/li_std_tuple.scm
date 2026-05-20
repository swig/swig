(if (not (= (sum-pair-values (make-int-double 3 4.5)) 7.5))
  (error "bad sum-pair-values"))

(if (not (= (sum-pair-values (pass-tuples (make-int-double 1 2.5) (make-int-double 10 20.0))) 33.5))
  (error "bad pass-tuples"))
