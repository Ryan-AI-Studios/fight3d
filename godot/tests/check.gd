# Counts checks for the runner. Suites call these from their run function.
extends RefCounted

const PRINT_LIMIT: int = 30

var suite: String = ""
var checks: int = 0
var failures: int = 0


func ok(passed: bool, message: String) -> void:
	checks += 1
	if passed:
		return
	failures += 1
	if failures <= PRINT_LIMIT:
		print("FAIL %s: %s" % [suite, message])


func equal(actual: Variant, expected: Variant, message: String) -> void:
	var same: bool = typeof(actual) == typeof(expected) and actual == expected
	ok(same, "%s (expected %s, got %s)" % [message, expected, actual])
