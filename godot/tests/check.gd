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
	ok(same(actual, expected), "%s (expected %s, got %s)" % [message, expected, actual])


## Equality in which types count all the way down: == alone says [1.0] is [1].
static func same(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	if a is Array:
		if a.size() != b.size():
			return false
		for i: int in a.size():
			if not same(a[i], b[i]):
				return false
		return true
	if a is Dictionary:
		if a.size() != b.size():
			return false
		var keys: Array = b.keys()
		for key: Variant in a:
			# A dictionary finds a String under a StringName, so compare the types too.
			var at: int = keys.find(key)
			if at < 0 or typeof(keys[at]) != typeof(key) or not same(a[key], b[key]):
				return false
		return true
	return a == b
