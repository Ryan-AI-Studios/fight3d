# Which device each player holds: joining, losing a controller and rejoining.
extends RefCounted

const Codes := preload("res://input/codes.gd")
const Sampler := preload("res://input/sampler.gd")

# A player's controller went away: the game should pause.
signal device_lost(slot: int)
signal joined(slot: int, device: int)

const NONE: int = -2
const KEYBOARD: int = Sampler.KEYBOARD

var devices: Array[int] = [NONE, NONE]
var lost: Array[bool] = [false, false]


# Call with any event while joining is open. Returns the slot joined, or -1.
func try_join(event: InputEvent, profiles: Array) -> int:
	if not _is_join_press(event):
		return -1
	var device: int = Sampler.device_of(event)
	var slot: int = -1
	if device == KEYBOARD and devices.has(KEYBOARD):
		# The second keyboard player is told apart by pressing a key from their
		# half that the first player was not using alone.
		var first: int = devices.find(KEYBOARD)
		var other: int = 1 - first
		var id: String = Codes.key(Codes.physical(event as InputEventKey))
		if devices[other] == NONE and _uses(profiles[other].layouts["kb_shared"], id) \
				and not _uses(profiles[first].layouts["kb_solo"], id):
			slot = other
	elif not devices.has(device):
		# A player waiting to come back is served first.
		for candidate: int in [1, 0]:
			if devices[candidate] == NONE and (lost[candidate] or not lost[1 - candidate]):
				slot = candidate
	if slot != -1:
		devices[slot] = device
		lost[slot] = false
		joined.emit(slot, device)
	return slot


func disconnect_device(device: int) -> void:
	var slot: int = devices.find(device)
	if device < 0 or slot == -1: # only controllers can be lost
		return
	devices[slot] = NONE
	lost[slot] = true
	device_lost.emit(slot)


func leave_all() -> void:
	devices = [NONE, NONE]
	lost = [false, false]


# The layout a player's device uses, or "" when they have none.
func layout_for(slot: int) -> String:
	if devices[slot] == NONE:
		return ""
	if devices[slot] != KEYBOARD:
		return "pad"
	return "kb_shared" if devices[1 - slot] == KEYBOARD else "kb_solo"


static func _is_join_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key := event as InputEventKey
		return key.pressed and not key.echo and not Codes.RESERVED_KEYS.has(Codes.physical(key))
	if event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		return button.pressed and not Codes.RESERVED_BUTTONS.has(int(button.button_index))
	return false


static func _uses(layout: Dictionary, id: String) -> bool:
	return layout.values().any(func(list: Array) -> bool:
		return list.any(func(binding: Array) -> bool: return binding.has(id)))
