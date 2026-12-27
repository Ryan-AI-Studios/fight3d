# Menu commands from any controller or keyboard. These are fixed, not taken from
# bindings, so no set of bindings can lock a player out of the menus.
extends RefCounted

const Codes := preload("res://input/codes.gd")

const PUSH: float = 0.6
const LET_GO: float = 0.3
const BUTTONS: Dictionary = {JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down",
	JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right", JOY_BUTTON_START: "stop"}
const KEYS: Dictionary = {KEY_UP: "up", KEY_DOWN: "down", KEY_LEFT: "left", KEY_RIGHT: "right",
	KEY_W: "up", KEY_S: "down", KEY_A: "left", KEY_D: "right", KEY_ENTER: "accept",
	KEY_KP_ENTER: "accept", KEY_SPACE: "accept", KEY_BACKSPACE: "back", KEY_ESCAPE: "stop"}

const Labels := preload("res://input/labels.gd")

# Stick directions currently pushed, as "device:input id".
var held: Dictionary = {}
# Given a device, the naming style of its controller.
var style_of: Callable = func(device: int) -> String:
	return Labels.style_for(Input.get_joy_name(device)) \
			if Input.get_connected_joypads().has(device) else "xbox"


# Nintendo players confirm with the right-hand button, their A.
static func accept_button(style: String) -> int:
	return JOY_BUTTON_B if style == "nintendo" else JOY_BUTTON_A


static func back_button(style: String) -> int:
	return JOY_BUTTON_A if style == "nintendo" else JOY_BUTTON_B


func drop(device: int) -> void:
	for id: String in held.keys():
		if id.begins_with("%d:" % device):
			held.erase(id)


# Returns "up", "down", "left", "right", "accept", "back", "stop" or "".
func read(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			return KEYS.get(Codes.physical(key), "")
	elif event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		if button.pressed:
			return _button(int(button.button_index), button.device)
	elif event is InputEventJoypadMotion:
		return _stick(event as InputEventJoypadMotion)
	return ""


func _button(index: int, device: int) -> String:
	var style: String = style_of.call(device)
	if index == accept_button(style):
		return "accept"
	if index == back_button(style):
		return "back"
	return BUTTONS.get(index, "")


func _stick(event: InputEventJoypadMotion) -> String:
	if event.axis != JOY_AXIS_LEFT_X and event.axis != JOY_AXIS_LEFT_Y:
		return ""
	var horizontal: bool = event.axis == JOY_AXIS_LEFT_X
	var command: String = ""
	for side: int in [-1, 1]:
		var direction: String = ("left" if side < 0 else "right") if horizontal \
				else ("up" if side < 0 else "down")
		var id: String = "%d:ls:%s" % [event.device, direction]
		var amount: float = event.axis_value * side
		if amount >= PUSH and not held.has(id):
			held[id] = true
			command = direction
		elif amount < LET_GO:
			held.erase(id)
	return command
