# Gives controls saved before there was a Jump button one, without losing any
# binding the player made.
extends RefCounted

const Codes := preload("res://input/codes.gd")
const Labels := preload("res://input/labels.gd")
const Presets := preload("res://input/presets.gd")

const NAMES: Dictionary = {"pad": "controller", "kb_solo": "keyboard", "kb_shared": "shared keyboard"}
## Inputs to try, in order, when the preset's own Jump button is already in use.
const SPARE: Dictionary = {
	"pad": ["btn:0", "btn:9", "trig:4", "btn:10", "trig:5", "btn:2", "btn:3", "btn:1", "btn:7",
		"btn:8", "btn:4"],
	"kb": [KEY_SPACE, KEY_V, KEY_B, KEY_N, KEY_M, KEY_C, KEY_X, KEY_Z, KEY_Q, KEY_E, KEY_SHIFT,
		KEY_CTRL, KEY_ALT, KEY_TAB, KEY_COMMA, KEY_PERIOD, KEY_SLASH, KEY_KP_0, KEY_1, KEY_2,
		KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0],
}


## data is a parsed save. Returns {"data", "message"}: the same data and no
## message unless it is from before Jump.
static func add_jump(data: Variant, slot: int) -> Dictionary:
	var same: Dictionary = {"data": data, "message": ""}
	if not data is Dictionary or not data.get("layouts") is Dictionary \
			or not Presets.NAMES.has(str(data.get("preset"))):
		return same
	var saved: Dictionary = data.layouts
	for layout: String in Presets.LAYOUTS:
		if not saved.get(layout) is Dictionary or (saved[layout] as Dictionary).has("jump"):
			return same
	var preset: String = data.preset
	var fresh: Dictionary = Presets.build(preset, slot)
	var next: Dictionary = (data as Dictionary).duplicate(true)
	var untouched: bool = saved == Presets.build_before_jump(preset, slot)
	var placed: PackedStringArray = []
	if untouched:
		next.layouts = fresh
	for layout: String in Presets.LAYOUTS:
		if not untouched:
			next.layouts[layout]["jump"] = _spare(next.layouts[layout], fresh[layout].jump, layout)
		var names: PackedStringArray = []
		for binding: Array in next.layouts[layout].jump:
			names.append(Labels.binding(binding, "xbox"))
		placed.append("%s: %s" % [NAMES[layout], " or ".join(names)])
	var note: String = "Player %d now has a Jump button (%s)." % [slot + 1, ", ".join(placed)]
	if not untouched:
		note += " Your other buttons are unchanged."
	elif Presets.BEFORE_JUMP.has(preset):
		note += " Energy moved to RB and Ultimate to LB."
	return {"data": next, "message": note}


# The preset's Jump bindings that are free here, or the first spare input.
static func _spare(actions: Dictionary, wanted: Array, layout: String) -> Array:
	var used: Array = []
	for action: String in actions:
		# Whether the file is any good is judged later; here it may hold anything.
		if not actions[action] is Array:
			continue
		for binding: Variant in actions[action]:
			if binding is Array:
				used.append_array(binding)
	var free: Array = wanted.filter(
			func(binding: Array) -> bool: return not used.has(binding[0]))
	if not free.is_empty():
		return free
	for entry: Variant in SPARE["pad" if layout == "pad" else "kb"]:
		var id: String = entry if entry is String else Codes.key(entry)
		if not used.has(id):
			return [[id]]
	return []
