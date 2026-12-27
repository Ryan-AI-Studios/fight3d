# Synthetic device events for the input and controls screen suites.
extends RefCounted

const Codes := preload("res://input/codes.gd")


static func key(code: int, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code as Key
	event.pressed = pressed
	return event


static func button(index: int, pressed: bool, device: int = 0) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index as JoyButton
	event.pressed = pressed
	event.device = device
	return event


static func axis(index: int, value: float, device: int = 0) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = index as JoyAxis
	event.axis_value = value
	event.device = device
	return event


# Events that press or release a binding input such as "btn:2" or "ls:up".
static func input(id: String, pressed: bool, device: int = 0) -> Array[InputEvent]:
	var parts: PackedStringArray = id.split(":")
	match parts[0]:
		"key":
			return [key(parts[1].to_int(), pressed)]
		"btn":
			return [button(parts[1].to_int(), pressed, device)]
		"trig":
			return [axis(parts[1].to_int(), 1.0 if pressed else 0.0, device)]
	var base: int = JOY_AXIS_LEFT_X if parts[0] == "ls" else JOY_AXIS_RIGHT_X
	var horizontal: bool = parts[1] == "left" or parts[1] == "right"
	var sign_of: float = -1.0 if parts[1] == "left" or parts[1] == "up" else 1.0
	return [axis(base + (0 if horizontal else 1), sign_of if pressed else 0.0, device)]


# An empty save folder for one suite.
static func clean_folder(name: String) -> String:
	var folder: String = "user://test_" + name
	if not DirAccess.dir_exists_absolute(folder):
		return folder
	for file_name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file_name))
	return folder
