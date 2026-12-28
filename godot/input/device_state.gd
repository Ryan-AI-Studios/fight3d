# What one device is doing, built from its events. A press shorter than a tick
# stays visible until the tick has been read.
extends RefCounted

const Codes := preload("res://input/codes.gd")
const Stick := preload("res://input/stick.gd")

const TRIGGER_PRESS: float = 0.35
const TRIGGER_RELEASE: float = 0.25
# Axis values arrive in 32 bits, so 35% can read as a hair under.
const SLACK: float = 0.0001

var _down: Dictionary = {} # id -> tick of the press
var _latched: Dictionary = {} # id -> tick of a press not yet read
var _sticks: Dictionary = {"ls": Stick.new(), "rs": Stick.new()}
var _stick_down: Dictionary = {} # id -> tick the direction began
var _axes: Dictionary = {} # axis -> where it is now


func feed(event: InputEvent, tick: int) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.echo:
			_set_down(Codes.key(Codes.physical(key)), key.pressed, tick)
	elif event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		_set_down(Codes.button(button.button_index), button.pressed, tick)
	elif event is InputEventJoypadMotion:
		_motion(event as InputEventJoypadMotion, tick)


func _motion(event: InputEventJoypadMotion, tick: int) -> void:
	var value: float = event.axis_value
	_axes[event.axis] = value
	match event.axis:
		JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
			(_sticks["ls"] as Stick).move(event.axis == JOY_AXIS_LEFT_X, value)
		JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
			(_sticks["rs"] as Stick).move(event.axis == JOY_AXIS_RIGHT_X, value)
		JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT:
			var id: String = Codes.trigger(event.axis)
			if value >= TRIGGER_PRESS - SLACK:
				_set_down(id, true, tick)
			elif value < TRIGGER_RELEASE - SLACK:
				_set_down(id, false, tick)


func axis(index: int) -> float:
	return _axes.get(index, 0.0)


func is_down(id: String) -> bool:
	return _down.has(id)


func _set_down(id: String, pressed: bool, tick: int) -> void:
	if not pressed:
		_down.erase(id)
	elif not _down.has(id):
		_down[id] = tick
		_latched[id] = tick


# What is down or pressed and not yet read, leaving it unread. Sticks are left out.
func peek() -> Dictionary:
	var active: Dictionary = _latched.duplicate()
	active.merge(_down, true)
	return active


# Reads one tick: every input active during it, mapped to the tick its press began.
func read(tick: int) -> Dictionary:
	var active: Dictionary = _latched.duplicate()
	active.merge(_down, true)
	var seen: Dictionary = {}
	for name: String in _sticks:
		for direction: String in (_sticks[name] as Stick).sample():
			var id: String = name + ":" + direction
			seen[id] = _stick_down.get(id, tick)
	_stick_down = seen
	active.merge(seen)
	_latched.clear()
	return active
