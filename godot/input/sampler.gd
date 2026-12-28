# Collects events per device and answers, once per tick, which actions are held.
extends RefCounted

const Actions := preload("res://input/actions.gd")
const DeviceState := preload("res://input/device_state.gd")

const KEYBOARD: int = -1
# Both inputs of a two-input binding must be pressed this close together.
const CHORD_WINDOW: int = 4

var tick: int = 0
var focused: bool = true
var _devices: Dictionary = {} # device -> DeviceState


# Keyboard events and the first controller both report device 0, so keys get their own.
static func device_of(event: InputEvent) -> int:
	if event is InputEventKey:
		return KEYBOARD
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return event.device
	return -100


func feed(event: InputEvent) -> void:
	var device: int = device_of(event)
	if not focused or device < KEYBOARD:
		return
	if not _devices.has(device):
		_devices[device] = DeviceState.new()
	(_devices[device] as DeviceState).feed(event, tick)


# Losing focus forgets everything held, so nothing stays stuck down.
func set_focus(value: bool) -> void:
	focused = value
	if not value:
		_devices.clear()


func drop(device: int) -> void:
	_devices.erase(device)


# A device's buttons and keys as they stand, without reading the tick.
func peek(device: int) -> Dictionary:
	return (_devices[device] as DeviceState).peek() if _devices.has(device) else {}


# Where an axis of this device is now, and whether an input of it is held.
func axis(device: int, index: int) -> float:
	return (_devices[device] as DeviceState).axis(index) if _devices.has(device) else 0.0


func is_down(device: int, id: String) -> bool:
	return _devices.has(device) and (_devices[device] as DeviceState).is_down(id)


# Call exactly once per tick. Returns device -> {input id: press tick}.
func read_tick() -> Dictionary:
	var frame: Dictionary = {}
	for device: int in _devices:
		frame[device] = (_devices[device] as DeviceState).read(tick)
	tick += 1
	return frame


# The actions that the active inputs of one device hold down under a layout.
static func held(active: Dictionary, layout: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for action: String in layout:
		for binding: Array in layout[action]:
			if _matches(active, binding):
				result[action] = true
	return result


static func _matches(active: Dictionary, binding: Array) -> bool:
	for id: String in binding:
		if not active.has(id):
			return false
	return binding.size() == 1 or absi(int(active[binding[0]]) - int(active[binding[1]])) <= CHORD_WINDOW
