# Names for physical inputs, as stored in bindings:
#   key:<physical keycode>  btn:<button>  trig:<axis>  ls:<dir>  rs:<dir>
extends RefCounted

const DIRECTIONS: PackedStringArray = ["up", "down", "left", "right"]
# Start, Guide and Escape always work the menus, so they cannot be bound.
const RESERVED_BUTTONS: Array[int] = [JOY_BUTTON_GUIDE, JOY_BUTTON_START]
const RESERVED_KEYS: Array[int] = [KEY_ESCAPE]


static func key(code: int) -> String:
	return "key:%d" % code


static func button(index: int) -> String:
	return "btn:%d" % index


static func trigger(axis: int) -> String:
	return "trig:%d" % axis


static func physical(event: InputEventKey) -> int:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


# True when id is a bindable input of the given kind: "pad" or "key".
static func is_valid(id: String, kind: String) -> bool:
	var parts: PackedStringArray = id.split(":")
	if parts.size() != 2:
		return false
	if parts[0] == "ls" or parts[0] == "rs":
		return kind == "pad" and DIRECTIONS.has(parts[1])
	if not parts[1].is_valid_int() or str(parts[1].to_int()) != parts[1]:
		return false
	var number: int = parts[1].to_int()
	match parts[0]:
		"key":
			return kind == "key" and number > 0 and not RESERVED_KEYS.has(number)
		"btn":
			return kind == "pad" and number >= 0 and number < JOY_BUTTON_SDL_MAX \
					and not RESERVED_BUTTONS.has(number)
		"trig":
			return kind == "pad" and (number == JOY_AXIS_TRIGGER_LEFT or number == JOY_AXIS_TRIGGER_RIGHT)
	return false
