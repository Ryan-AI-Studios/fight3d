# Shakes each player's own controller for the blows of sound/weight.gd. Nothing
# for a keyboard, for the computer or a dummy, or while the match waits.
extends Node

const Volume := preload("res://view/sound/volume.gd")

## [seconds after the blow, weak motor, strong motor, seconds it lasts] for the
## one struck. The weak motor is the fine, fast one.
const TIERS: Dictionary = {
	"block": [[0.0, 0.3, 0.0, 0.06]],
	"light": [[0.0, 0.3, 0.0, 0.06]],
	"heavy": [[0.0, 0.0, 0.6, 0.12]],
	"counter": [[0.0, 0.0, 0.6, 0.12]],
	# A thump that swells.
	"launch": [[0.0, 0.0, 0.45, 0.07], [0.07, 0.3, 0.8, 0.18]],
	"slam": [[0.0, 0.5, 0.95, 0.2]],
	"last": [[0.0, 0.3, 0.8, 0.45]],
	"final": [[0.0, 0.3, 0.8, 0.45]],
}
## The one who struck feels this much of it. One who blocks feels the block; the
## one blocked feels nothing.
const ATTACKER: float = 0.5
## How long a blow's id is remembered, in blows.
const REMEMBERED: int = 200

## The calls to the controllers. Tests stand others in.
var start: Callable = Input.start_joy_vibration
var stop: Callable = Input.stop_joy_vibration
## Each player's device, or less than 0 for none, a keyboard among them.
var devices: Callable = func() -> Array: return [-1, -1]
## Whether each player is a person at the controls.
var humans: Array = [true, true]
var _done: Array = []
## [seconds left, device, weak, strong, duration] still to start.
var _later: Array = []
## Device to [strength, seconds left] of what it was last told.
var _now: Dictionary = {}


func _ready() -> void:
	Input.joy_connection_changed.connect(_connection)


func feel(blows: Array) -> void:
	for blow: Dictionary in blows:
		if _done.has(blow.id):
			continue
		_done.append(blow.id)
		if _done.size() > REMEMBERED:
			_done.pop_front()
		_tell(int(blow.on), blow.tier, 1.0)
		if blow.tier != "block":
			_tell(int(blow.by), blow.tier, ATTACKER)


## Once for each drawn frame. waiting is true while the match stands still.
func frame(delta: float, waiting: bool) -> void:
	if waiting:
		halt()
		return
	for device: int in _now.keys():
		_now[device][1] -= delta
		if _now[device][1] <= 0.0:
			_now.erase(device)
	for entry: Array in _later.duplicate():
		entry[0] -= delta
		if entry[0] <= 0.0:
			_later.erase(entry)
			_shake(entry[1], entry[2], entry[3], entry[4])


func halt() -> void:
	_later.clear()
	for device: int in _now.keys():
		stop.call(device)
	_now.clear()


## A new fight: its blows are counted afresh.
func clear() -> void:
	halt()
	_done.clear()


func _tell(slot: int, tier: String, part: float) -> void:
	var device: int = devices.call()[slot]
	var scale: float = part * Volume.rumble_strength
	if not humans[slot] or device < 0 or scale <= 0.0:
		return
	for step: Array in TIERS[tier]:
		if step[0] <= 0.0:
			_shake(device, step[1] * scale, step[2] * scale, step[3])
		else:
			_later.append([step[0], device, step[1] * scale, step[2] * scale, step[3]])


# A weaker blow does not cut a stronger one short.
func _shake(device: int, weak: float, strong: float, seconds: float) -> void:
	var strength: float = maxf(weak, strong)
	if _now.has(device) and strength < float(_now[device][0]):
		return
	_now[device] = [strength, seconds]
	start.call(device, weak, strong, seconds)


func _connection(device: int, connected: bool) -> void:
	if connected:
		return
	stop.call(device)
	_now.erase(device)
	_later = _later.filter(func(entry: Array) -> bool: return entry[1] != device)


func _exit_tree() -> void:
	halt()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		halt()
