# Checks that a loaded start state is built like a fresh one.
extends RefCounted

## Lists that are empty in a fresh state, with what one of their entries holds.
## A list that is not named here must still be empty.
const ENTRIES: Dictionary = {"presses": {"at": 0, "new": 0, "held": 0},
		"projectiles": {"who": 0, "move": "", "x": 0, "y": 0, "z": 0, "vx": 0, "vz": 0}}


## True when value has the template's types, keys and list lengths.
static func matches(value: Variant, template: Variant, name: String = "") -> bool:
	if typeof(value) != typeof(template):
		return false
	if value is Dictionary:
		if value.size() != template.size():
			return false
		for key: Variant in template:
			if not value.has(key) or not matches(value[key], template[key], str(key)):
				return false
	elif value is Array:
		if template.is_empty():
			for entry: Variant in value:
				if not ENTRIES.has(name) or not matches(entry, ENTRIES[name]):
					return false
		elif value.size() != template.size():
			return false
		else:
			for i: int in value.size():
				if not matches(value[i], template[i]):
					return false
	return true
