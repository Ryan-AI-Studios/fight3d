# The sounds of Energy that last, or that no event tells of: a charge and its
# lock, the wind in flight and the Ultimate's scene. Read from the states, and
# cut off when their reason is gone.
extends RefCounted

const Scene := preload("res://view/energy/ultimate_scene.gd")
const Units := preload("res://view/units.gd")

## The scene's sounds, each at the tick of the scene it starts on.
const STORM: Array = [[0, "storm_open"], [Scene.SIDE, "storm_draw"], [Scene.DASH, "storm_cuts"],
		[Scene.SHEATHE + 8, "storm_sheathe"], [Scene.CLICK, "storm_click"],
		[Scene.CLICK + 3, "storm_burst"]]

## What the last states asked to be heard: [name, tick, place].
var cues: Array = []
## [name, fighter] of a lasting sound that ended while the other's went on.
var ended: Array = []
## Per fighter: a charge is sounding, its lock has, and a shot is in the air.
var _charging: Array[bool] = [false, false]
var _locked: Array[bool] = [false, false]
var _flying: Array[bool] = [false, false]
## The scene tick last seen, or -1 with no scene, and how much of it was left.
var _scene: int = -1
var _left: int = 0


## Call once for each tick. Returns the names to cut off and fills cues and
## ended. A lasting cue names its fighter after its place.
func stops(state: Dictionary, rules: Dictionary) -> Array[String]:
	cues = []
	ended = []
	var over: Array = []
	var cut: Array[String] = []
	var tick: int = state.tick
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		var at: Vector3 = Units.point(fighter.x, fighter.y, fighter.z)
		var move: Dictionary = {} if fighter.attack == "" \
				else rules.fighters[fighter.who].moves[fighter.attack]
		var charging: bool = not move.is_empty() and move.kind == "beam" \
				and int(fighter.attack_tick) < int(move.start)
		if charging and not _charging[i]:
			cues.append(["energy_charge", tick, at, i])
			_locked[i] = false
		elif _charging[i] and not charging:
			cut.append("energy_charge")
			over.append(["energy_charge", i])
		_charging[i] = charging
		if charging and not _locked[i] \
				and int(fighter.attack_tick) >= int(move.start) - int(rules.combat.beam_lock_ticks):
			_locked[i] = true
			cues.append(["energy_lock", tick, at])
		var flying: bool = state.projectiles.any(
				func(shot: Dictionary) -> bool: return int(shot.who) == i)
		if flying and not _flying[i]:
			cues.append(["wind_flight", tick, at, i])
		elif _flying[i] and not flying:
			cut.append("wind_flight")
			over.append(["wind_flight", i])
		_flying[i] = flying
	# The two share a name: one's end must not silence the other's. Where one
	# begins as the other ends, the old sound is cut and the new one heard.
	for shared: Array in [["energy_charge", _charging], ["wind_flight", _flying]]:
		if (shared[1] as Array).has(true) \
				and not cues.any(func(cue: Array) -> bool: return cue[0] == shared[0]):
			while cut.has(shared[0]):
				cut.erase(shared[0])
			ended.append_array(over.filter(
					func(entry: Array) -> bool: return entry[0] == shared[0]))
	_storm(state, rules, cut)
	return cut


func _storm(state: Dictionary, rules: Dictionary, cut: Array[String]) -> void:
	if Scene.striker(state) < 0:
		# Ended with much of it left: it was skipped.
		if _scene >= 0 and _left > 1:
			for entry: Array in STORM:
				cut.append(entry[1])
		_scene = -1
		return
	var total: int = Scene.move_of(state, rules).scene
	var now: int = total - int(state.scene_left)
	for entry: Array in STORM:
		if int(entry[0]) > _scene and int(entry[0]) <= now:
			cues.append([entry[1], state.tick, Vector3.ZERO])
	_scene = now
	_left = state.scene_left


func clear() -> void:
	cues = []
	ended = []
	_charging = [false, false]
	_flying = [false, false]
	_scene = -1
