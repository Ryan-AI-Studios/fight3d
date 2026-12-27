# Which actions to light in the test panel for one tick.
extends RefCounted

const Actions := preload("res://input/actions.gd")
const Bits := preload("res://input/bits.gd")
const Hub := preload("res://input/hub.gd")
const Sampler := preload("res://input/sampler.gd")

# A tap stays lit long enough to be seen.
const LINGER: int = 10

var _left: Dictionary = {} # name -> ticks still lit


# Reads the tick and returns the names to light.
func update(hub: Hub, player: int, layout: String) -> Dictionary:
	var frame: Dictionary = hub.sampler.read_tick()
	var held: Dictionary = {}
	for device: int in devices(hub, player, layout, frame.keys()):
		held.merge(Sampler.held(frame.get(device, {}), hub.profiles[player].layouts[layout]))
	var word: int = Actions.word(held, player == 0)
	for name: String in ["up", "down", "left", "right"]:
		held.erase(name)
		if word & int(Actions.BIT[name]):
			held[name] = true
	for name: String in _left.keys():
		_left[name] -= 1
		if _left[name] <= 0:
			_left.erase(name)
	for name: String in held:
		_left[name] = LINGER
	return _left


# The player's own device when it fits the list shown. Otherwise any device of
# the right kind that the other player is not holding.
static func devices(hub: Hub, player: int, layout: String, seen: Array) -> Array:
	var own: int = hub.router.devices[player]
	var pad: bool = layout == "pad"
	if own != hub.router.NONE and (own >= 0) == pad:
		return [own]
	return seen.filter(func(device: int) -> bool:
		return (device >= 0) == pad and (not pad or device != hub.router.devices[1 - player]))
