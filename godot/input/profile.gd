# One player's bindings: for each layout, each action has a list of bindings,
# and each binding is one input or two pressed together.
extends RefCounted

const Actions := preload("res://input/actions.gd")
const Codes := preload("res://input/codes.gd")
const Presets := preload("res://input/presets.gd")

const VERSION: int = 1
const MAX_BINDINGS: int = 8

var slot: int = 0
var preset: String = "standard"
var layouts: Dictionary = {}


func _init(player_slot: int = 0, preset_name: String = "standard") -> void:
	slot = player_slot
	use_preset(preset_name)


# Choosing a preset, or resetting, replaces every layout.
func use_preset(preset_name: String) -> void:
	preset = preset_name
	layouts = Presets.build(preset, slot)


func is_changed() -> bool:
	return layouts != Presets.build(preset, slot)


# Other actions that already use any input of this binding.
func conflicts(layout: String, action: String, binding: Array) -> PackedStringArray:
	var found: PackedStringArray = []
	for other: String in Actions.ALL:
		if other != action and (layouts[layout][other] as Array).any(
				func(existing: Array) -> bool: return _shares(existing, binding)):
			found.append(other)
	return found


# Gives an action a binding. replace drops its old ones. take removes the
# inputs from other actions. Returns the required actions this would leave
# with nothing, or the action itself for a binding that is not one input or two
# different ones valid for the layout: when anything is returned, nothing changes.
func assign(layout: String, action: String, binding: Array, replace: bool, take: bool) -> PackedStringArray:
	if binding.size() < 1 or binding.size() > 2 or (binding.size() == 2 and binding[0] == binding[1]):
		return PackedStringArray([action])
	var kind: String = "pad" if layout == "pad" else "key"
	for id: String in binding:
		if not Codes.is_valid(id, kind):
			return PackedStringArray([action])
	var next: Dictionary = (layouts[layout] as Dictionary).duplicate(true)
	if take:
		for other: String in Actions.ALL:
			if other != action:
				next[other] = (next[other] as Array).filter(
						func(existing: Array) -> bool: return not _shares(existing, binding))
	if replace:
		next[action] = []
	var list: Array = next[action]
	if not list.any(func(existing: Array) -> bool: return _same(existing, binding)):
		if list.size() >= MAX_BINDINGS:
			list.pop_front()
		list.append(binding.duplicate())
	return _commit(layout, next)


func remove_last(layout: String, action: String) -> PackedStringArray:
	var next: Dictionary = (layouts[layout] as Dictionary).duplicate(true)
	(next[action] as Array).pop_back()
	return _commit(layout, next)


func _commit(layout: String, next: Dictionary) -> PackedStringArray:
	var missing: PackedStringArray = []
	for action: String in Actions.REQUIRED:
		if (next[action] as Array).is_empty():
			missing.append(action)
	if missing.is_empty():
		layouts[layout] = next
	return missing


static func _shares(a: Array, b: Array) -> bool:
	return a.any(func(id: String) -> bool: return b.has(id))


static func _same(a: Array, b: Array) -> bool:
	return a.size() == b.size() and a.all(func(id: String) -> bool: return b.has(id)) \
			and b.all(func(id: String) -> bool: return a.has(id))


func to_data() -> Dictionary:
	return {"version": VERSION, "preset": preset, "layouts": layouts.duplicate(true)}


# Takes parsed JSON. Returns false, changing nothing, unless all of it is sound.
func from_data(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var version: Variant = data.get("version")
	if not (version is float or version is int) or version != VERSION:
		return false
	var name: Variant = data.get("preset")
	var source: Variant = data.get("layouts")
	if not name is String or not Presets.NAMES.has(name) or not source is Dictionary:
		return false
	var result: Dictionary = {}
	for layout: String in Presets.LAYOUTS:
		var actions: Variant = source.get(layout)
		if not actions is Dictionary or actions.size() != Actions.ALL.size():
			return false
		var kind: String = "pad" if layout == "pad" else "key"
		for action: String in Actions.ALL:
			if not _sound(actions.get(action), kind, Actions.REQUIRED.has(action)):
				return false
		result[layout] = (actions as Dictionary).duplicate(true)
	preset = name
	layouts = result
	return true


static func _sound(list: Variant, kind: String, required: bool) -> bool:
	if not list is Array or list.size() > MAX_BINDINGS or (required and list.is_empty()):
		return false
	for binding: Variant in list:
		if not binding is Array or binding.size() < 1 or binding.size() > 2:
			return false
		for id: Variant in binding:
			if not id is String or not Codes.is_valid(id, kind):
				return false
		if binding.size() == 2 and binding[0] == binding[1]:
			return false
	return true
