# Draws between two finished states. It never writes to the simulation.
extends Node3D

const Units := preload("res://view/units.gd")
const Arena := preload("res://view/effects/arena_mood.gd")
const Bodies := preload("res://view/bodies.gd")
const FightCamera := preload("res://view/fight_camera.gd")
## Meters a tick the camera rises or settles for one up on his staff.
const LOFT_PACE: float = 0.07
const DebugView := preload("res://view/debug_view.gd")
const Gait := preload("res://view/gait.gd")
const Art := preload("res://view/model/art.gd")
const ModelFighter := preload("res://view/model/model_fighter.gd")
const Attacks := preload("res://sim/attacks.gd")
const ViewMoves := preload("res://view/view_moves.gd")
const ThrowView := preload("res://view/throw_view.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const EnergyGlow := preload("res://view/energy/energy_glow.gd")
const SceneView := preload("res://view/energy/scene_view.gd")
const EchoShow := preload("res://view/energy/echo_show.gd")
const FinalShow := preload("res://view/final/final_show.gd")
const Shiver := preload("res://view/shiver.gd")

## Off for the tests, which measure stand-ins: posing models as well takes far longer.
static var models: bool = true

const MODELLED: Array[String] = ["itsuki", "shihou"]
## Two shades of Itsuki's blue, told apart at a glance.
const COLORS: Array[Color] = [Color(0.1, 0.24, 0.8), Color(0.25, 0.68, 0.9)]

## How high a standing chest is, as a fraction of height.
const CHEST: float = AttackPose.CHEST

var debug: Node3D
var arena: Arena
var _rules: Dictionary
var _bodies: Array[Node3D] = []
## Per fighter: the finished model posed after the stand-in, or null.
var _models: Array[ModelFighter] = [null, null]
var _named: Array[String] = []
var _camera: Camera3D
var _falls := preload("res://view/fall_record.gd").new()
## How high the camera is making room, for one who is up on his staff, and the
## tick it was last moved on.
var _lofted: float = 0.0
var _lofted_tick: float = 0.0
var _gaits: Array[Gait] = [Gait.new(), Gait.new()]
var _throws := ThrowView.new()
var final := FinalShow.new()
var _echoes := EchoShow.new()
var _clock := preload("res://view/still_clock.gd").new()
## The state before the last picture drawn, and how far from it toward the newest.
var older_drawn: Dictionary = {}
var blend_drawn: float = 1.0
## Per fighter: how strongly Energy shows, 0 to 1.
var lit: Array[float] = [0.0, 0.0]


func build(rules: Dictionary) -> void:
	_rules = rules
	_throws.flight = float(rules.combat.fall_ticks)
	arena = Arena.new()
	add_child(arena)
	arena.build(float(rules.arena.radius) / Units.METER)
	var heights: Array[float] = []
	for i: int in 2:
		var height: float = float(rules.fighters[i].height) / Units.METER
		var body: Node3D = Bodies.make(rules.fighters[i].name, height, i)
		add_child(body)
		_bodies.append(body)
		heights.append(height)
		_dress(i, String(rules.fighters[i].name).to_lower(), height)
	_camera = FightCamera.new()
	add_child(_camera)
	add_child(final)
	add_child(_echoes)
	debug = DebugView.new()
	add_child(debug)
	debug.build(rules, heights)
	debug.visible = false


# Shows the finished model in the stand-in's place, when its art is there. The
# hidden stand-in still makes every pose.
func _dress(i: int, name: String, height: float) -> void:
	_named.append(name)
	# Only these have models the game can drive yet.
	var art: Dictionary = Art.manifest(name) if models and MODELLED.has(name) else {}
	for shape: Node in _bodies[i].find_children("*", "GeometryInstance3D", true, false):
		if art.is_empty():
			# A stand-in is lit as a finished model is, or its far side goes black.
			(shape as GeometryInstance3D).set_layer_mask_value(Arena.MODEL_LAYER, true)
		else:
			(shape as GeometryInstance3D).visible = false
	if art.is_empty():
		return
	_models[i] = ModelFighter.new()
	add_child(_models[i])
	# The second of two alike wears a lighter cloth.
	_models[i].build(art, height, Bodies.shade(String(_rules.fighters[i].name), i), i, i == 1 and _bodies.size() > 1 and _named[0] == name)


## Shows the stone copies to be drawn while the match loads, or takes them down.
func ready_echoes(on: bool, at: Vector3) -> void:
	if on:
		_echoes.make_ready(_rules, _models, at)
	else:
		_echoes.put_away()


func model(i: int) -> ModelFighter:
	return _models[i]


## Whether a fighter's art has him crumple when struck down.
func crumples(i: int) -> bool:
	var lie: RefCounted = _models[i].get("_lie") if _models[i] != null else null
	return lie != null and lie.get("crumple") != null


func body(i: int) -> Node3D:
	return _bodies[i]


## Follows the feet. Call with every state, in order, even those not drawn.
func observe(state: Dictionary) -> void:
	_throws.observe(state)
	_clock.see(state)
	_camera.call("follow", state)
	_falls.see(state, _rules)
	for i: int in 2:
		_gaits[i].observe(state.fighters[i], _rules, state.tick)


## blend runs from 0 at the older state to 1 at the newer one.
func draw_between(older: Dictionary, newer: Dictionary, blend: float) -> void:
	var points: Array[Vector3] = []
	if _clock.went_back(newer) or newer.phase == "opening" and older.phase != "opening":
		older = newer
		_lofted = 0.0
		_gaits = [Gait.new(), Gait.new()]
		for model: ModelFighter in _models:
			if model != null:
				model.reset()
	observe(older)
	observe(newer)
	final.after.see(newer)
	blend = _clock.reach(newer, blend)
	for i: int in 2:
		var from: Dictionary = older.fighters[i]
		var to: Dictionary = newer.fighters[i]
		points.append(Units.point(from.x, from.y, from.z).lerp(Units.point(to.x, to.y, to.z), blend))
	older_drawn = older
	blend_drawn = blend
	var into: float = -1.0 + (0.0 if int(newer.freeze) > 0 else blend)
	var clock: float = _clock.now(newer, into)
	var scene: Dictionary = SceneView.bodies(self, newer, blend)
	# Hair and coat would swing for a second from the jump into the scene's poses.
	if (int(older.scene_left) == 0) != (int(newer.scene_left) == 0):
		for model: ModelFighter in _models:
			if model != null:
				model.cloth.reset()
	var drawn: Array[Dictionary] = []
	for i: int in 2:
		var to: Dictionary = newer.fighters[i]
		var other: Dictionary = newer.fighters[1 - i]
		var yaw: float = -lerp_angle(Units.radians(older.fighters[i].facing),
				Units.radians(to.facing), blend)
		drawn.append({"at": points[i], "yaw": yaw})
		_throws.place(drawn[i], to, other, i, float(to.action_tick) + into,
				float(other.action_tick) + into, _rules.fighters)
		if not scene.is_empty():
			drawn[i] = {"at": scene.at[i], "yaw": scene.yaw[i]}
	for i: int in 2:
		var to: Dictionary = final.after.shown(newer.fighters[i], i)
		var at: Vector3 = drawn[i].at
		var yaw: float = final.after.yaw(newer, _rules, i, drawn[i].yaw)
		var body := Transform3D(Basis(Vector3.UP, yaw), at)
		var shape: Dictionary = _walking(i, int(older.tick), int(newer.tick), blend, body).merged(_clock.seen_of(newer, i))
		# What an attack in the air is aimed at: the opponent's chest.
		var chest: Vector3 = (drawn[1 - i].at as Vector3) + Vector3.UP * CHEST * float(_rules.fighters[1 - i].height) / Units.METER
		shape.chest = body.affine_inverse() * drawn[1 - i].get("middle", chest)
		ThrowView.seen_by(drawn[i], body)
		if drawn[i].has("middle"):
			shape.over = {"middle": body.affine_inverse() * (drawn[i].middle as Vector3),
					"turn": drawn[i].turn}
		var move: Dictionary = {} if to.attack == "" else Attacks.move_of(to, _rules)
		lit[i] = EnergyGlow.amount(move, float(to.attack_tick) + into)
		final.after.pose(shape, newer, _rules, i, blend, _models[i])
		if not scene.is_empty():
			# The scene's own poses, over a body that is doing nothing.
			to = SceneView.idle(to, scene.pose[i])
			move = {}
			shape = {"over": scene.pose[i]}
			# A stand-in has no scabbard: its blade is taken as put away.
			if scene.get("stowed", [false, false])[i] and _models[i] == null:
				scene.pose[i].length = 0.01
			lit[i] = scene.get("glow", 1.0) if i == scene.who else 0.0
		var there: bool = not (scene.get("gone", [false, false])[i] if not scene.is_empty() \
				else final.after.gone(newer, _rules, i))
		(_bodies[i] as Node3D).visible = there
		if _models[i] != null:
			_models[i].visible = there
		(_bodies[i] as Node3D).transform = body
		_bodies[i].call("pose", to, _rules, float(to.action_tick) + into, float(to.attack_tick) + into,
				shape)
		if _models[i] != null:
			_models[i].transform = body
			_models[i].face_wanted = "" if scene.is_empty() else scene.face[i]
			_models[i].moments = ModelFighter.Face.moments(newer, i, move,
					float(to.attack_tick) + into, _bodies[i].call("joints").get("rides", false))
			_models[i].toppled = shape.get("over", {}).get("down", false)
			_models[i].fell = _falls.told(i, to, into, drawn[i].get("throw", {}))
			var steps: RefCounted = _models[i].retarget.lunge.chase
			_models[i].retarget.lunge.see(to, to.action_tick + into, newer.fighters[1 - i], _bodies[1 - i], _rules)
			steps.see(_models[i].transform, move, float(to.attack_tick) + into, clock,
					_models[i].retarget.lunge.reel.kind != "")
			ModelFighter.Noto.carry(_models[i].retarget.arms, scene if i == scene.get("who", -1) else {})
			if not _clock.holds(i, not scene.is_empty() or final.after.became != ""):
				_models[i].follow(_bodies[i].call("joints"), to, {} if move.is_empty() \
						else preload("res://view/reach_in.gd").told(ViewMoves.for_body(move), to, _rules, shape), clock, float(to.attack_tick) + into,
						shape.get("chest", Vector3.INF))
			Shiver.shake(_models[i], newer, i, _rules,
					CHEST * float(_rules.fighters[i].height) / Units.METER)
			_models[i].energy(lit[i], not ViewMoves.thrown_or_fired(move), 1.0 if scene.is_empty() else ModelFighter.SCENE_GLOW)
			if not scene.is_empty() and i == scene.who:
				_models[i].sheathe(scene.get("sheathed", -1000.0), scene.get("click", 54.0))
			elif final.after.at_ease(i):
				_models[i].sheathe()
			elif not scene.is_empty() and scene.get("stowed", [false, false])[i]:
				_models[i].sheathe(0.0, 1.0, false)
		debug.call("show_fighter", i, points[i], yaw, to)
		arena.back.ground(i, _bodies[i].transform if there
				else Transform3D(Basis(), Vector3.UP * 100.0), _bodies[i].call("joints"))
	for i: int in 2:
		if _models[i] != null:
			var there: Vector3 = _models[1 - i].head_point() if _models[1 - i] != null \
					else (drawn[1 - i].at as Vector3) + Vector3.UP * 1.45
			_models[i].look(there, clock)
	var view: float = lerp_angle(Units.radians(older.view), Units.radians(newer.view), blend)
	var room := Vector3.UP * _loft(float(older.tick) + blend)
	_camera.call("frame", drawn[0].at + room, drawn[1].at + room, view * Units.TURN / TAU, room.y, float(older.tick) + blend)
	SceneView.aim(_camera, scene, newer, _rules, blend)
	arena.face(_camera.transform)
	final.draw(self, newer, blend)
	_echoes.draw(newer, _rules, into, _models)
	arena.hush(final.floor_calm())


# How much higher to frame, going there a little each tick: knocked off, he
# must not take the whole view down with him at once.
func _loft(tick: float) -> float:
	var wanted: float = 0.0
	for body: Node3D in _bodies:
		wanted = maxf(wanted, float((body.call("joints") as Dictionary).get("lofted", 0.0)) * 0.5)
	# Time gone back is another moment altogether: nothing is eased from.
	if tick < _lofted_tick:
		_lofted = wanted
	_lofted = move_toward(_lofted, wanted, LOFT_PACE * clampf(tick - _lofted_tick, 0.0, 6.0))
	_lofted_tick = tick
	return _lofted


# The gait between the two states, with its feet brought into the body's space.
func _walking(i: int, older: int, newer: int, blend: float, body: Transform3D) -> Dictionary:
	var to: Dictionary = _gaits[i].record(newer)
	var from: Dictionary = _gaits[i].record(older)
	var shape: Dictionary = {}
	# The trunk's lean and the sword outlast the walking they came from.
	var drag: Vector3 = (from.get("drag", Vector3.ZERO) as Vector3).lerp(
			to.get("drag", Vector3.ZERO), blend)
	if to.has("tilt"):
		shape.tilt = lerpf(from.get("tilt", 0.0), to.tilt, blend)
		shape.drag = body.basis.inverse() * drag
	if not to.has("feet"):
		if to.has("entry"):
			shape.entry = to.entry
		return shape
	if not from.has("feet"):
		from = to
	var feet: Array[Vector3] = []
	for foot: int in 2:
		var at: Vector3 = (from.feet[foot] as Vector3).lerp(to.feet[foot], blend)
		feet.append(body.affine_inverse() * at)
	shape.merge({"feet": feet, "hip": lerpf(from.hip, to.hip, blend),
			"lean": lerpf(from.lean, to.lean, blend)})
	return shape


func camera() -> Camera3D:
	return _camera


## The drawn left palm in the world.
func palm(i: int) -> Vector3:
	return _models[i].palm() if _models[i] != null else _bodies[i].call("palm")


func rules() -> Dictionary:
	return _rules
