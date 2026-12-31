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


## Says in the one agreed form that something was not checked, and why: the kind
## is "art" (finished art or models missing or off), "screen" or "system".
## tools/verify.mjs adds these up, and where the art is here an "art" one fails it.
## It counts as a check, so that a suite that only skips is not one that did nothing.
func skip(kind: String, why: String) -> void:
	checks += 1
	print("SKIPPED [%s] %s: %s" % [kind, suite, why])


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
		for key: Variant in a:
			# A dictionary finds a String under a StringName, so match keys as
			# strictly as values.
			var found: bool = false
			for other: Variant in b.keys():
				if same(key, other):
					found = same(a[key], b[other])
					break
			if not found:
				return false
		return true
	return a == b
