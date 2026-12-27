# Listens for the next input, or two pressed together, to put in a binding.
# It finishes when the first of them is let go, or when there are two.
extends RefCounted

const Codes := preload("res://input/codes.gd")

const TIMEOUT_TICKS: int = 360
const TRIGGER_PRESS: float = 0.5
const TRIGGER_RELEASE: float = 0.25

var kind: String # "pad" or "key"
var inputs: Array[String] = []
var ticks_left: int = TIMEOUT_TICKS
# The controller being read, once it has pressed something.
var device: int = -1
# Pushed already when listening began, so ignored until let go.
var _ignored: Dictionary = {}


func _init(input_kind: String, already_held: Dictionary = {}) -> void:
	kind = input_kind
	_ignored = already_held.duplicate()


# Returns "" to keep listening, or "done", "cancel" or "wrong".
func feed(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.echo:
			return ""
		var code: int = Codes.physical(key)
		if key.pressed and Codes.RESERVED_KEYS.has(code):
			return "cancel"
		return _change(Codes.key(code), "key", key.pressed, Codes.key(code))
	if event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		if button.pressed and Codes.RESERVED_BUTTONS.has(int(button.button_index)):
			return "cancel"
		return _from_pad(button.device, Codes.button(button.button_index), button.pressed)
	if event is InputEventJoypadMotion:
		return _motion(event as InputEventJoypadMotion)
	return ""


func _motion(event: InputEventJoypadMotion) -> String:
	var value: float = event.axis_value
	if event.axis == JOY_AXIS_TRIGGER_LEFT or event.axis == JOY_AXIS_TRIGGER_RIGHT:
		var id: String = Codes.trigger(event.axis)
		if value >= TRIGGER_PRESS:
			return _from_pad(event.device, id, true)
		return _from_pad(event.device, id, false) if value < TRIGGER_RELEASE else ""
	if event.axis > JOY_AXIS_RIGHT_Y:
		return ""
	var stick: String = "ls" if event.axis <= JOY_AXIS_LEFT_Y else "rs"
	var horizontal: bool = event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_RIGHT_X
	var sides: Array = ["left", "right"] if horizontal else ["up", "down"]
	var result: String = ""
	for side: int in 2:
		var id: String = stick + ":" + sides[side]
		var amount: float = value * (-1.0 if side == 0 else 1.0)
		if amount >= 0.6:
			# One direction per stick, so a diagonal push is not read as two inputs.
			if not inputs.any(func(other: String) -> bool: return other.begins_with(stick)):
				result = _from_pad(event.device, id, true)
		elif amount < 0.3 and result == "":
			result = _from_pad(event.device, id, false)
	return result


func _from_pad(from: int, id: String, pressed: bool) -> String:
	if not inputs.is_empty() and from != device:
		return ""
	var held_as: String = "%d:%s" % [from, id]
	var result: String = _change(id, "pad", pressed, held_as)
	if pressed and inputs.size() == 1 and inputs[0] == id:
		device = from
	return result


# held_as is the name this input has in the menu's held inputs.
func _change(id: String, from: String, pressed: bool, held_as: String) -> String:
	if not pressed:
		_ignored.erase(held_as)
		return "done" if inputs.has(id) else ""
	# A stick already held keeps sending motion, which is not a new press.
	if _ignored.has(held_as):
		return ""
	if from != kind:
		return "wrong"
	if inputs.has(id) or not Codes.is_valid(id, kind):
		return ""
	inputs.append(id)
	return "done" if inputs.size() == 2 else ""
