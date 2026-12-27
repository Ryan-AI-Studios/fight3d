# Godot reads every JSON number as a decimal. This turns whole ones into
# integers and refuses the rest, so no decimal can reach the simulation.
extends RefCounted

## Above this a JSON number no longer holds every whole value.
const EXACT_LIMIT: float = 9007199254740992.0


## Returns {"value": ..., "error": ""}. error names the first bad value.
static func parse(text: String, label: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"value": null, "error": "%s: line %d: %s" % [label, json.get_error_line(),
				json.get_error_message()]}
	var errors: Array[String] = []
	var value: Variant = _convert(json.data, label, errors)
	return {"value": value, "error": "" if errors.is_empty() else errors[0]}


static func _convert(value: Variant, path: String, errors: Array[String]) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			var number: float = value
			if number != floorf(number) or absf(number) >= EXACT_LIMIT:
				errors.append("%s: %s is not a whole number" % [path, number])
				return 0
			return int(number)
		TYPE_DICTIONARY:
			var from: Dictionary = value
			var result: Dictionary = {}
			for key: String in from:
				result[key] = _convert(from[key], path + "." + key, errors)
			return result
		TYPE_ARRAY:
			var list: Array = value
			var converted: Array = []
			for i: int in list.size():
				converted.append(_convert(list[i], "%s[%d]" % [path, i], errors))
			return converted
		_:
			return value
