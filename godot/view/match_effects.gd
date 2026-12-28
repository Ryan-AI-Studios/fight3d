# Shows the effects of a match. Reads the confirmed events and the states,
# never writes to either, and runs the effects' clock: it stops with the match
# and a hit's freeze holds the trails.
extends Node3D

const Effects := preload("res://view/effects/effects.gd")
const Contacts := preload("res://view/match_contacts.gd")
const Reactions := preload("res://sim/reactions.gd")
const Attacks := preload("res://sim/attacks.gd")

## One long frame moves the effects no further than this.
const LONGEST_STEP: float = 0.05
## The drawn swing begins this many ticks before the first live one.
const LEAD: int = 3
## Ticks before a fall ends at which the body reaches the floor.
const FLOOR_EARLY: int = 5
## Blade places kept from before the swing was reported.
const KEPT: int = 8

var effects: Effects
## True while loading; the match must not run yet.
var warming: bool = false
## The kinds of the last tick's events, for tests and picture scripts.
var last_kinds: Array = []
var _view: Node3D
## Per fighter: inner and outer marker on the blade, and on the kicking foot.
var _blades: Array = []
var _feet: Array = []
## Per fighter: drawn places of the weapon during the wind-up, newest last.
var _past: Array = [[], []]
var _swinging: Array[String] = ["", ""]
## Per fighter: the dust of a knockdown that waits for the body to land.
var _falling: Array = [null, null]
var _clock: float = 0.0
var _tick: int = 0
var _held: bool = false
var _waiting: bool = false


func build(view: Node3D) -> void:
	_view = view
	effects = Effects.new()
	effects.automatic = false
	add_child(effects)
	for i: int in 2:
		var blade: Node3D = view.body(i).blade()
		# Children of the blade, so they follow its drawn length.
		_blades.append([_marker(blade, Vector3(-0.45, 0.0, 0.0)), _marker(blade, Vector3(0.5, 0.0, 0.0))])
		var foot: Node3D = view.body(i).kicking_foot()
		_feet.append([_marker(foot, Vector3(-0.02, -0.07, 0.0)), _marker(foot, Vector3(0.14, 0.13, 0.0))])


static func _marker(parent: Node3D, at: Vector3) -> Node3D:
	var marker := Node3D.new()
	marker.position = at
	parent.add_child(marker)
	return marker


## Quality and reduced flash, for F3, F4 and the tests.
func set_quality(level: int) -> void:
	effects.set_quality(level)


## Once for each tick, with its confirmed events and the state after it.
func observe(events: Array, state: Dictionary, rules: Dictionary) -> void:
	# A match that starts over counts from an earlier tick.
	if int(state.tick) < _tick:
		clear()
	_tick = state.tick
	_held = int(state.freeze) > 0
	last_kinds = events.map(func(event: Dictionary) -> String: return event.kind)
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		if _swinging[i] != "" and fighter.attack != _swinging[i]:
			effects.end_swing(i)
			_swinging[i] = ""
		_land_dust(i, fighter, rules)
	for event: Dictionary in Contacts.read(events, state, rules):
		var who: int = event.who
		if event.kind == "swing":
			_swing(event)
		elif event.kind == "knockdown":
			_falling[1 - who] = event
		else:
			effects.play(event)


func _swing(event: Dictionary) -> void:
	var who: int = event.who
	var markers: Array = _feet[who] if event.foot else _blades[who]
	effects.attach_blade(who, markers[0], markers[1])
	if effects.play(event):
		_swinging[who] = event.move
		var past: Array = []
		for i: int in range(_past[who].size() - 1, -1, -1):
			var entry: Array = _past[who][i]
			if _clock - float(entry[0]) > 0.001:
				past.append([_clock - float(entry[0]), entry[1 if event.foot else 3],
						entry[2 if event.foot else 4]])
		effects.seed_swing(who, past)


func _land_dust(i: int, fighter: Dictionary, rules: Dictionary) -> void:
	if _falling[i] == null:
		return
	if fighter.action != Reactions.FALL \
			or int(fighter.action_tick) >= int(rules.combat.fall_ticks) - FLOOR_EARLY:
		effects.play(_falling[i])
		_falling[i] = null


## Once for each drawn frame, after the bodies are posed. waiting is true while
## the match stands still for a menu or a lost controller.
func frame(delta: float, waiting: bool, state: Dictionary, rules: Dictionary) -> void:
	if waiting:
		# A flash or a shake must not stay on screen over a menu.
		if not _waiting:
			effects.screen.calm()
		_waiting = true
		return
	_waiting = false
	var step: float = minf(delta, LONGEST_STEP)
	if not _held:
		_clock += step
		_remember(state, rules)
	effects.advance(step, _held)
	_shake()


func _remember(state: Dictionary, rules: Dictionary) -> void:
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		if fighter.attack == "":
			_past[i].clear()
			continue
		var start: int = Attacks.move_of(fighter, rules).start
		if int(fighter.attack_tick) < start - LEAD or int(fighter.attack_tick) > start:
			_past[i].clear()
			continue
		_past[i].append([_clock, _feet[i][0].global_position, _feet[i][1].global_position,
				_blades[i][0].global_position, _blades[i][1].global_position])
		if _past[i].size() > KEPT:
			_past[i].pop_front()


func _shake() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var by: Vector2 = effects.shake_offset()
	camera.position += camera.basis.x * by.x + camera.basis.y * by.y


## A restart or rematch: nothing of the last fight stays.
func clear() -> void:
	effects.clear()
	for i: int in 2:
		_past[i].clear()
		_swinging[i] = ""
		_falling[i] = null
	_held = false
	_tick = 0
