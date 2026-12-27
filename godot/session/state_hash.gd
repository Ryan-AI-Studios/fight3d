# A number that is equal on every machine for equal states or rules.
extends RefCounted


## The answer for a value that has no hash. A real hash is never negative.
const UNHASHABLE: int = -1


## A 32 bit hash, or UNHASHABLE if anything inside is not an integer, a string,
## an array or a dictionary with text keys. This holds in release builds too.
static func of(value: Variant) -> int:
	var bytes := PackedByteArray()
	if not _write(value, bytes):
		return UNHASHABLE
	var result: int = 2166136261
	for byte: int in bytes:
		result = ((result ^ byte) * 16777619) & 0xFFFFFFFF
	return result


# Each value starts with a letter for its kind; keys are written in order.
static func _write(value: Variant, bytes: PackedByteArray) -> bool:
	match typeof(value):
		TYPE_INT:
			var number: int = value
			bytes.append_array(("i%d;" % number).to_utf8_buffer())
		TYPE_STRING:
			var text: String = value
			bytes.append_array(("s%d:%s" % [text.length(), text]).to_utf8_buffer())
		TYPE_ARRAY:
			var list: Array = value
			bytes.append_array(("a%d:" % list.size()).to_utf8_buffer())
			for item: Variant in list:
				if not _write(item, bytes):
					return false
		TYPE_DICTIONARY:
			var table: Dictionary = value
			var keys: Array = table.keys()
			for key: Variant in keys:
				if typeof(key) != TYPE_STRING:
					return false
			keys.sort()
			bytes.append_array(("d%d:" % keys.size()).to_utf8_buffer())
			for key: String in keys:
				_write(key, bytes)
				if not _write(table[key], bytes):
					return false
		_:
			return false
	return true
