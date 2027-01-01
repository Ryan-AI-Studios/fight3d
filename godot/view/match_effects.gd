# Shows the effects of a match. Reads the confirmed events and the states,
# never writes to either, and runs the effects' clock: it stops with the match
# and a hit's freeze holds the trails.
extends Node3D

const Effects := preload("res://view/effects/effects.gd")
const Contacts := preload("res://view/match_contacts.gd")
const ViewMoves := preload("res://view/view_moves.gd")
const GuardPoint := preload("res://view/effects/guard_point.gd")
const ModelContact := preload("res://view/model_contact.gd")
const Units := preload("res://view/units.gd")
const Parts := preload("res://view/effect_parts.gd")
const Reactions := preload("res://sim/reactions.gd")
const Attacks := preload("res://sim/attacks.gd")
const Thrust := preload("res://view/thrust_pose.gd")
const Look := preload("res://view/effects/look.gd")
const EnergyShow := preload("res://view/energy/thrown_shows.gd")
const UltimateShow := preload("res://view/energy/scene_shows.gd")
const EnergyWarm := preload("res://view/energy/energy_warm.gd")

## One long frame moves the effects no further than this.
const LONGEST_STEP: float = 0.05
## Ticks before the first live one from which the weapon's places are kept. A
## sword is still swinging then; a kick's leg has to travel from further back.
const LEAD: int = 3
const KICK_LEAD: int = 6
## Seconds of places kept: as much as a trail shows, at any frame rate.
const KEPT_SECONDS: float = 0.1
## Seconds a line about a changed setting stays on screen.
const MESSAGE_TIME: float = 2.0
const QUALITY_NAMES: Array[String] = ["low", "medium", "high"]
## The middle of the arena, where the warm-up effects are played.
const WARM_AT := Vector3(0.0, 1.2, 0.0)

var effects: Effects
var energy_show := EnergyShow.new()
var ultimate_show := UltimateShow.new()
## True while loading.
var warming: bool = false
## The kinds of the last tick's events, for tests and picture scripts.
var last_kinds: Array = []
var _view: Node3D
## Markers on the seen sword and kicking foot, two per fighter.
var _blades: Array = []
var _feet: Array = []
## Two markers across the point, for a thrust's streak.
var _points: Array = []
## Per fighter: drawn places of the weapon during the wind-up, newest last.
var _past: Array = [[], []]
var _swinging: Array[String] = ["", ""]
## Per fighter: the dust of a knockdown that waits for the body to land.
var _falling: Array = [null, null]
## Per fighter: the blow of a throw, which waits for the same moment.
var _slam: Array = [null, null]
var _sprung: Array = [0, 0]
var landings := preload("res://view/crumple_landings.gd").new()
# The last tick's blows, waiting for its bodies, and the events that came after.
var _landing: Array = []
var _clock: float = 0.0
var _tick: int = 0
var _phase: String = ""
var _held: bool = false
var _waiting: bool = false
var _message: Label
var _message_left: float = 0.0


func build(view: Node3D) -> void:
	_view = view
	effects = Effects.new()
	effects.automatic = false
	add_child(effects)
	# Under the effects, so that hiding them hides these too.
	effects.add_child(energy_show)
	effects.add_child(ultimate_show)
	for i: int in 2:
		var markers: Array = Parts.weapon_markers(view.model(i), view.body(i).blade())
		_blades.append(markers[0])
		_points.append(markers[1])
		var foot: Node3D = view.body(i).kicking_foot()
		# From a little up the shin to the toes: short and narrow, and a leg
		# swinging in any direction sweeps one of the two across the other.
		_feet.append([Parts.marker(foot.get_parent(), foot.position + Vector3(0.0, 0.18, 0.0)),
				Parts.marker(foot, Vector3(0.16, -0.02, 0.0))])
	_message = Parts.message_label(self)


## Draws every effect once behind a plain cover, so that the first hit does not
## stutter. Without a screen there is nothing to prepare.
func warm_up(uncover: Callable = Callable()) -> void:
	if DisplayServer.get_name() == "headless":
		return
	warming = true
	var layer := CanvasLayer.new()
	# Over the fight's text and the controls screen.
	layer.layer = 20
	var cover := ColorRect.new()
	cover.color = Color(0.02, 0.02, 0.03)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cover)
	add_child(layer)
	# The camera is placed by the first drawn frame.
	await get_tree().process_frame
	# Taken out of the scene meanwhile, there is nothing left to prepare.
	if is_inside_tree():
		await effects.warm_up(WARM_AT)
	if is_inside_tree():
		await EnergyWarm.run(effects, _view, WARM_AT)
	if is_inside_tree():
		await _view.final.warm_up(WARM_AT)
		await _view.arena.warm_up()
		if uncover.is_valid():
			uncover.call()
	layer.queue_free()
	warming = false


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	# Under the loading cover the kept choice is not on yet: see picture.gd.
	if key == null or not key.pressed or key.echo or warming:
		return
	if key.physical_keycode == KEY_F3:
		# Down from high, then round again.
		set_quality(posmod(effects.quality - 1, QUALITY_NAMES.size()))
		_say("Effect quality: " + QUALITY_NAMES[effects.quality])
	elif key.physical_keycode == KEY_F4:
		effects.set_reduced_flash(not effects.reduced_flash)
		_say("Reduced flash: " + ("on" if effects.reduced_flash else "off"))


func _say(text: String) -> void:
	_message.text = text
	_message_left = MESSAGE_TIME


func message() -> String:
	return _message.text


## Quality and reduced flash, for F3, F4 and the tests.
func set_quality(level: int) -> void:
	effects.set_quality(level)
	_view.arena.set_quality(level)


## Once for each tick, with its confirmed events and the state after it.
func observe(events: Array, state: Dictionary, rules: Dictionary) -> void:
	# A match that starts over counts from an earlier tick.
	if int(state.tick) < _tick:
		clear()
	# Nor when a new round opens.
	if state.phase == "opening" and _phase != "opening":
		clear()
	_phase = state.phase
	# No frame drew that tick: the bodies will not be its own.
	if int(state.tick) != _tick:
		_land_blows(false)
	_tick = state.tick
	_held = int(state.freeze) > 0
	last_kinds = events.map(func(event: Dictionary) -> String: return event.kind)
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		if _swinging[i] != "" and fighter.attack != _swinging[i]:
			effects.end_swing(i)
			_swinging[i] = ""
		_land_dust(i, fighter, rules)
		landings.dust(effects, i, state)
	for event: Dictionary in Contacts.read(events, state, rules):
		var who: int = event.who
		if event.kind == "knockdown":
			if not landings.keep(1 - who, event, state):
				_falling[1 - who] = event
		elif event.get("lands", false):
			_slam[1 - who] = event
		elif event.kind != "swing" and event.has("move"):
			# Placed on the blade or foot, which is drawn there with the next frame.
			var fighter: Dictionary = state.fighters[who]
			var move: Dictionary = Attacks.move_of(fighter, rules) if fighter.attack == event.move \
					and not event.get("echo", false) and not ViewMoves.thrown_or_fired(
							Attacks.move_of(fighter, rules)) else {}
			_landing.append([event, move])
		# One on the staff is not moved to a body; dust waits for the drawn staff.
		elif not _landing.is_empty() or event.kind == "grow" or event.get("on_staff", false):
			_landing.append([event, {}])
		else:
			_show(event)
	# A cut stopped on the tick it began has its trail ended here: nothing above
	# had seen it running.
	for event: Dictionary in events:
		if event.kind == "deflected" and not event.get("echo", false):
			var attacker: int = 1 - int(event.who)
			effects.end_swing(attacker)
			_swinging[attacker] = ""
			# Nor may one of its swings still waiting start afterwards.
			_landing = _landing.filter(func(b: Array) -> bool: return b[0].kind != "swing" or b[0].who != attacker)


func _show(event: Dictionary) -> void:
	if event.kind == "swing":
		_swing(event)
	else:
		effects.play(GuardPoint.place(event, _blades, _feet))


# Plays what waits, the blows on the bodies if those are still their tick's.
func _land_blows(on_bodies: bool = true) -> void:
	for blow: Array in _landing:
		var event: Dictionary = blow[0]
		if on_bodies and event.kind == "grow":
			event.position = Parts.staff_end(_view.body(event.who))
		# One struck down in the same tick no longer has its blade out.
		# A blow on the staff stays there: the body is high above it.
		if on_bodies and not (blow[1] as Dictionary).is_empty() and not event.get("on_staff", false):
			event.position = ModelContact.place(_view, event, blow[1], _blades)
		_show(event)
	_landing.clear()


func _swing(event: Dictionary) -> void:
	var who: int = event.who
	var markers: Array = _feet[who] if event.foot else _weapon_markers(who, event.move)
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


func _weapon_markers(who: int, move: String) -> Array:
	# Shihou's poke streaks as a thrust does, though his own poses draw it.
	return _points[who] if Thrust.THRUSTS.has(move) or move == "Stone Poke" else _blades[who]


func _land_dust(i: int, fighter: Dictionary, rules: Dictionary) -> void:
	Parts.land(effects, _falling, _slam, _sprung, i, fighter, rules)


## Once for each drawn frame, after the bodies are posed. waiting is true while
## the match stands still for a menu or a lost controller.
func frame(delta: float, waiting: bool, state: Dictionary, rules: Dictionary) -> void:
	_message_left = maxf(_message_left - delta, 0.0)
	if _message_left == 0.0:
		_message.text = ""
	if warming:
		return
	if waiting:
		# A flash or a shake must not stay on screen over a menu.
		if not _waiting:
			effects.screen.calm()
		_waiting = true
		return
	_waiting = false
	_land_blows()
	var step: float = minf(delta, LONGEST_STEP)
	if not _held:
		_clock += step
		_remember(state, rules)
	energy_show.draw(state, rules, _view, effects.hits.heat)
	ultimate_show.draw(state, rules, _view.blend_drawn, effects)
	effects.advance(step, _held)
	Parts.shake(get_viewport().get_camera_3d(), effects.shake_offset())


func _remember(state: Dictionary, rules: Dictionary) -> void:
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		if fighter.attack == "":
			_past[i].clear()
			continue
		var move: Dictionary = Attacks.move_of(fighter, rules)
		var lead: int = KICK_LEAD if move.kind == "kick" else LEAD
		if int(fighter.attack_tick) < int(move.start) - lead or int(fighter.attack_tick) > int(move.start):
			_past[i].clear()
			continue
		var weapon: Array = _weapon_markers(i, fighter.attack)
		_past[i].append([_clock, _feet[i][0].global_position, _feet[i][1].global_position,
				weapon[0].global_position, weapon[1].global_position])
		while _clock - float(_past[i][0][0]) > KEPT_SECONDS:
			_past[i].pop_front()


## A restart or rematch: nothing of the last fight stays.
func clear() -> void:
	effects.clear()
	energy_show.clear()
	ultimate_show.clear()
	for i: int in 2:
		_past[i].clear()
		_swinging[i] = ""
		_falling[i] = null
		_slam[i] = null
	_landing.clear()
	_held = false
	_tick = 0
