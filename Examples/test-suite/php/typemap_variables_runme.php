<?php

require "tests.php";

$a = new StructA();
$b = new StructB();

$a->member = 42;
check::equal($a->member_has_expected_value(), true, "StructA member_has_expected_value");
$b->member = 99;
check::equal($b->member_has_expected_value(), true, "StructB member_has_expected_value");

check::done();
