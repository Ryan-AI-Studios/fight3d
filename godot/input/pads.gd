# What Windows does to a controller, put right in one place before anything in
# the game hears it. Everything that receives raw engine events passes them
# through filter once.
extends RefCounted

# Controllers that the older Windows route (DirectInput) reports with triggers
# resting at half their range. The same maker and product numbers also turn up
# on the normal route, where nothing is wrong, so only the whole ID counts.
const HALF_RANGE_IDS: PackedStringArray = [
	"0300c6515e040000130b000000000000",
	"030000005e040000130b000000000000",
]
const REST: float = 0.5
# A resting trigger wanders a little around the middle.
const REST_CEILING: float = 0.55

# These three are replaced by tests, which have no controller to ask.
var on_windows: bool = OS.get_name() == "Windows"
var id_of: Callable = func(device: int) -> String:
	return Input.get_joy_guid(device) if Input.get_connected_joypads().has(device) else ""
var name_of: Callable = func(device: int) -> String:
	return Input.get_joy_name(device) if Input.get_connected_joypads().has(device) else ""
# The controller last pressed or pushed far, or -1.
var last_used: int = -1
var _raw: Dictionary = {} # device -> {trigger axis: value as the system gave it}


# Returns the event to act on. The one passed in is left as it was.
func filter(event: InputEvent) -> InputEvent:
	var button := event as InputEventJoypadButton
	if button != null and button.pressed:
		last_used = button.device
	var motion := event as InputEventJoypadMotion
	if motion == null:
		return event
	if absf(motion.axis_value) > 0.75:
		last_used = motion.device
	if motion.axis != JOY_AXIS_TRIGGER_LEFT and motion.axis != JOY_AXIS_TRIGGER_RIGHT:
		return event
	if not _raw.has(motion.device):
		_raw[motion.device] = {}
	_raw[motion.device][motion.axis] = motion.axis_value
	if not corrects(motion.device):
		return event
	var fixed := motion.duplicate() as InputEventJoypadMotion
	fixed.axis_value = from_half_range(motion.axis_value)
	return fixed


static func from_half_range(value: float) -> float:
	return 0.0 if value <= REST_CEILING else clampf((value - REST) / (1.0 - REST), 0.0, 1.0)


func corrects(device: int) -> bool:
	return on_windows and HALF_RANGE_IDS.has(str(id_of.call(device)).to_lower())


# A trigger as the system gave it, or null when it has not sent anything yet.
func raw_trigger(device: int, axis: int) -> Variant:
	return _raw.get(device, {}).get(axis)


func drop(device: int) -> void:
	_raw.erase(device)
	if last_used == device:
		last_used = -1


# How the controller reaches the game, in words for the controller check.
func route(device: int) -> String:
	if corrects(device):
		return "Older Windows route (DirectInput). Triggers are corrected."
	if not on_windows:
		return "Standard route."
	# The engine's controller layer marks the kind of driver near the end of the ID.
	match str(id_of.call(device)).substr(28, 2):
		"78":
			return "Normal Windows route (XInput)."
		"00":
			return "Older Windows route (DirectInput). Nothing is corrected."
	return "Another Windows route."
