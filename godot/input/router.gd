# Which device each player holds: joining, losing a controller and rejoining.
extends RefCounted

const Codes := preload("res://input/codes.gd")
const Sampler := preload("res://input/sampler.gd")

# A player's controller went away: the game should pause.
signal device_lost(slot: int)
signal joined(slot: int, device: int)
# A join that brought a player back to a match already going.
signal returned(slot: int)

const NONE: int = -2
const KEYBOARD: int = Sampler.KEYBOARD

var devices: Array[int] = [NONE, NONE]
var lost: Array[bool] = [false, false]
# What tells one controller from another. The device number may change when a
# controller reconnects, so its owner is remembered by this instead.
var identity_of: Callable = func(device: int) -> String:
	return Input.get_joy_guid(device) if Input.get_connected_joypads().has(device) else ""
# The controller each player last held, kept while they are without it.
var _owners: Array[String] = ["", ""]


# Call with any event while joining is open, a player is lost or can_reclaim.
# Returns the slot joined, or -1.
func try_join(event: InputEvent, profiles: Array) -> int:
	if not _is_join_press(event):
		return -1
	var device: int = Sampler.device_of(event)
	var waiting: bool = lost.has(true)
	var slot: int = _owner_slot(device)
	var back: bool = slot != -1
	if slot == -1:
		if device == KEYBOARD and waiting:
			slot = _keyboard_return(event as InputEventKey, profiles)
		elif device == KEYBOARD and devices.has(KEYBOARD):
			slot = _second_keyboard(event as InputEventKey, profiles)
		elif not devices.has(device):
			# A player waiting to come back is served first.
			for candidate: int in [1, 0]:
				if devices[candidate] == NONE and (lost[candidate] or not waiting):
					slot = candidate
	if slot != -1:
		back = back or lost[slot]
		devices[slot] = device
		lost[slot] = false
		if device != KEYBOARD:
			_owners[slot] = identity_of.call(device)
		joined.emit(slot, device)
		if back:
			returned.emit(slot)
	return slot


# Whether this controller belongs to a player who is without theirs.
func can_reclaim(device: int) -> bool:
	return _owner_slot(device) != -1


func _owner_slot(device: int) -> int:
	if device < 0 or devices.has(device):
		return -1
	var identity: String = identity_of.call(device)
	if identity == "":
		return -1
	# A player still waiting comes before one who went on with the keyboard. Two
	# controllers of one model look alike, so then the first place is taken.
	for holding: int in [NONE, KEYBOARD]:
		for slot: int in 2:
			if devices[slot] == holding and _owners[slot] == identity:
				return slot
	return -1


# While a match waits, only Enter moves a player to the keyboard, so that keys
# pressed out of habit do not. If the other player already types, Enter may be
# theirs, so the lost player shares the keyboard as a second player joins it.
func _keyboard_return(event: InputEventKey, profiles: Array) -> int:
	if devices.has(KEYBOARD):
		var other: int = devices.find(KEYBOARD)
		return _second_keyboard(event, profiles) if lost[1 - other] else -1
	var code: int = Codes.physical(event)
	return lost.find(true) if code == KEY_ENTER or code == KEY_KP_ENTER else -1


# The second keyboard player is told apart by pressing a key from their half
# that the first player was not using alone.
func _second_keyboard(event: InputEventKey, profiles: Array) -> int:
	var other: int = 1 - devices.find(KEYBOARD)
	if devices[other] == NONE and share_keys(profiles).has(Codes.physical(event)):
		return other
	return -1


# The keys that let the other player join the one already typing.
func share_keys(profiles: Array) -> Array[Key]:
	var result: Array[Key] = []
	var first: int = devices.find(KEYBOARD)
	if first == -1:
		return result
	for bindings: Array in profiles[1 - first].layouts["kb_shared"].values():
		for binding: Array in bindings:
			for id: String in binding:
				var code := id.get_slice(":", 1).to_int() as Key
				if not Codes.RESERVED_KEYS.has(code) and not result.has(code) \
						and not _uses(profiles[first].layouts["kb_solo"], id):
					result.append(code)
	return result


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
	_owners = ["", ""]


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
		# F1 to F4 are the game's own keys, and take no one's place in a match.
		var code: int = Codes.physical(key)
		return key.pressed and not key.echo and not Codes.RESERVED_KEYS.has(code) \
				and (code < KEY_F1 or code > KEY_F4)
	if event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		return button.pressed and not Codes.RESERVED_BUTTONS.has(int(button.button_index))
	return false


static func _uses(layout: Dictionary, id: String) -> bool:
	return layout.values().any(func(list: Array) -> bool:
		return list.any(func(binding: Array) -> bool: return binding.has(id)))
