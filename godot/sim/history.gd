# Recent presses of one fighter, and the questions attacks will ask of them.
# Each entry is {"at": tick, "new": bits pressed then, "held": bits held then}.
extends RefCounted

const Intent := preload("res://sim/intent.gd")
const InputWord := preload("res://sim/input_word.gd")


static func record(fighter: Dictionary, rules: Dictionary, tick: int, pressed: int) -> void:
	var presses: Array = fighter.presses
	var memory: int = rules.movement.press_memory_ticks
	while not presses.is_empty() and tick - int(presses[0].at) > memory:
		presses.pop_front()
	if pressed != 0:
		presses.append({"at": tick, "new": pressed, "held": fighter.held})


## The direction an attack begun on this tick takes: what was held at the last
## direction press, if that was recent enough. 0 means a plain attack.
static func recent_direction(fighter: Dictionary, rules: Dictionary, tick: int) -> int:
	var at: int = _last(fighter, Intent.DIRECTIONS, tick, rules.movement.directional_window_ticks)
	if at < 0:
		return 0
	for press: Dictionary in fighter.presses:
		if press.at == at:
			return press.held
	return 0


## Down, then toward, recent enough for a sequence attack on this tick.
static func down_toward(fighter: Dictionary, rules: Dictionary, tick: int) -> bool:
	var toward: int = _last(fighter, Intent.TOWARD, tick, rules.movement.directional_window_ticks)
	if toward < 0:
		return false
	var down: int = _last(fighter, Intent.DOWN, toward - 1, rules.movement.sequence_window_ticks - 1)
	return down >= 0


## Down, then toward held with Energy: the Final Stroke's input. The press of
## Energy is remembered in the buffers, so it is told whether that is still so.
static func final_input(fighter: Dictionary, rules: Dictionary, tick: int,
		energy: bool) -> bool:
	if not energy or int(fighter.held) & Intent.TOWARD == 0:
		return false
	var toward: int = _last(fighter, Intent.TOWARD, tick, rules.movement.directional_window_ticks)
	if toward < 0:
		return false
	var earliest: int = tick - int(rules.combat.final_down_ticks)
	return _last(fighter, Intent.DOWN, toward - 1, toward - 1 - earliest) >= 0


## True on the tick the Deflect input is completed.
static func deflect_input(fighter: Dictionary, rules: Dictionary, tick: int) -> bool:
	var toward_now: bool = _last(fighter, Intent.TOWARD, tick, 0) >= 0
	if toward_now and int(fighter.word) & InputWord.GUARD != 0:
		return true
	if _last(fighter, Intent.GUARD, tick, 0) < 0:
		return false
	return _last(fighter, Intent.TOWARD, tick, rules.movement.deflect_guard_ticks) >= 0


# Tick of the newest press of any of the bits, from tick - window to tick; -1 if none.
static func _last(fighter: Dictionary, bits: int, tick: int, window: int) -> int:
	var presses: Array = fighter.presses
	for i: int in range(presses.size() - 1, -1, -1):
		var at: int = presses[i].at
		if at <= tick and tick - at <= window and int(presses[i]["new"]) & bits != 0:
			return at
	return -1
