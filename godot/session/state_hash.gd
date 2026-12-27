# A number that is equal on every machine for equal states or rules.
extends RefCounted


static func of(value: Variant) -> int:
	var bytes := PackedByteArray()
	_write(value, bytes)
	var result: int = 2166136261
	for byte: int in bytes:
		result = ((result ^ byte) * 16777619) & 0xFFFFFFFF
	return result


# Each value starts with a letter for its kind; keys are written in order.
static func _write(value: Variant, bytes: PackedByteArray) -> void:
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
				_write(item, bytes)
		TYPE_DICTIONARY:
			var table: Dictionary = value
			var keys: Array = table.keys()
			keys.sort()
			bytes.append_array(("d%d:" % keys.size()).to_utf8_buffer())
			for key: String in keys:
				_write(key, bytes)
				_write(table[key], bytes)
		_:
			assert(false, "only integers, strings, arrays and dictionaries are hashed")
