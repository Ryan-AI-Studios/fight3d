# The two volume settings and the strengths of rumble and camera shake, saved
# beside the controls, in tenths.
extends RefCounted

const STEPS: int = 10
const BUS: String = "Effects"
const Parts := preload("res://view/stage/parts.gd")
const NAMES: Array[String] = ["master", "effects", "rumble", "shake"]
const TITLES: Dictionary = {"master": "All sound", "effects": "Effects", "rumble": "Rumble",
		"shake": "Camera shake"}
## Rumble until the player has chosen.
const RUMBLE: int = 7
const MAX_BYTES: int = 4096
## No sample goes over this, however many sounds meet. Under the true peak of
## -1.5 that is wanted, as the wave rises higher between samples.
const CEILING: float = -3.0


## The strength in use, from 0 to 1.
static var rumble_strength: float = float(RUMBLE) / STEPS


static func path(folder: String) -> String:
	return folder.path_join("sound.json")


## Full volume and shake, and RUMBLE, for whatever is missing or cannot be read.
static func read(folder: String) -> Dictionary:
	var result: Dictionary = {"master": STEPS, "effects": STEPS, "rumble": RUMBLE, "shake": STEPS}
	var file: FileAccess = FileAccess.open(path(folder), FileAccess.READ) \
			if FileAccess.file_exists(path(folder)) else null
	if file == null or file.get_length() > MAX_BYTES:
		return result
	var parser := JSON.new()
	if parser.parse(file.get_buffer(file.get_length()).get_string_from_ascii()) != OK \
			or not parser.data is Dictionary:
		return result
	for name: String in NAMES:
		var value: Variant = (parser.data as Dictionary).get(name)
		# Clamped before it is made whole: a huge number would wrap round to silence.
		if value is float and is_finite(value):
			result[name] = int(clampf(value, 0.0, STEPS))
	return result


static func save(folder: String, volume: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(path(folder), FileAccess.WRITE)
	if file == null:
		return false
	return file.store_string(JSON.stringify(volume))


static func text(name: String, volume: Dictionary) -> String:
	return "%s: %d%%" % [TITLES[name], int(volume[name]) * 100 / STEPS]


## One step louder or quieter; around goes from full back to silent. False when
## it was already at that end.
static func turn(volume: Dictionary, name: String, by: int, around: bool) -> bool:
	var value: int = int(volume[name]) + by
	var next: int = posmod(value, STEPS + 1) if around else clampi(value, 0, STEPS)
	var changed: bool = next != int(volume[name])
	volume[name] = next
	return changed


static func apply(volume: Dictionary) -> void:
	rumble_strength = float(volume.get("rumble", RUMBLE)) / STEPS
	Parts.shake = float(volume.get("shake", STEPS)) / STEPS
	_set_bus(0, volume.master)
	_set_bus(bus(), volume.effects)


## The bus the sounds play on, made the first time it is asked for.
static func bus() -> int:
	var found: int = AudioServer.get_bus_index(BUS)
	if found < 0:
		AudioServer.add_bus()
		found = AudioServer.bus_count - 1
		AudioServer.set_bus_name(found, BUS)
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = CEILING
		limiter.pre_gain_db = 0.0
		AudioServer.add_bus_effect(found, limiter)
	return found


# Squared, so that the steps sound about even.
static func _set_bus(index: int, tenths: int) -> void:
	AudioServer.set_bus_mute(index, tenths <= 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(pow(maxi(tenths, 1) / float(STEPS), 2.0)))
