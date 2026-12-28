# Draws between two finished states. It never writes to the simulation.
extends Node3D

const Units := preload("res://view/units.gd")
const Arena := preload("res://view/effects/arena_mood.gd")
const StandIn := preload("res://view/stand_in.gd")
const FightCamera := preload("res://view/fight_camera.gd")
const DebugView := preload("res://view/debug_view.gd")
const Gait := preload("res://view/gait.gd")
const Art := preload("res://view/model/art.gd")
const ModelFighter := preload("res://view/model/model_fighter.gd")
const AttackPose := preload("res://view/attack_pose.gd")

## Off for the tests, which measure stand-ins: posing models as well takes far longer.
static var models: bool = true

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
var _gaits: Array[Gait] = [Gait.new(), Gait.new()]


func build(rules: Dictionary) -> void:
	_rules = rules
	arena = Arena.new()
	add_child(arena)
	arena.build(float(rules.arena.radius) / Units.METER)
	var heights: Array[float] = []
	for i: int in 2:
		var height: float = float(rules.fighters[i].height) / Units.METER
		var body := StandIn.new()
		add_child(body)
		body.build(height, COLORS[i])
		_bodies.append(body)
		heights.append(height)
		_dress(i, String(rules.fighters[i].name).to_lower(), height)
	_camera = FightCamera.new()
	add_child(_camera)
	debug = DebugView.new()
	add_child(debug)
	debug.build(rules, heights)
	debug.visible = false


# Shows the finished model in the stand-in's place, when its art is there. The
# hidden stand-in still makes every pose.
func _dress(i: int, name: String, height: float) -> void:
	_named.append(name)
	var art: Dictionary = Art.manifest(name) if models else {}
	if art.is_empty():
		return
	for shape: Node in _bodies[i].find_children("*", "GeometryInstance3D", true, false):
		(shape as GeometryInstance3D).visible = false
	_models[i] = ModelFighter.new()
	add_child(_models[i])
	# The second of two alike wears a lighter cloth.
	_models[i].build(art, height, COLORS[i], i, i == 1 and _bodies.size() > 1 and _named[0] == name)


func model(i: int) -> ModelFighter:
	return _models[i]


func body(i: int) -> Node3D:
	return _bodies[i]


## Follows the feet. Call with every state, in order, even those not drawn.
func observe(state: Dictionary) -> void:
	for i: int in 2:
		_gaits[i].observe(state.fighters[i], _rules, state.tick)


## blend runs from 0 at the older state to 1 at the newer one.
func draw_between(older: Dictionary, newer: Dictionary, blend: float) -> void:
	var points: Array[Vector3] = []
	observe(older)
	observe(newer)
	for i: int in 2:
		var from: Dictionary = older.fighters[i]
		var to: Dictionary = newer.fighters[i]
		var at: Vector3 = Units.point(from.x, from.y, from.z).lerp(Units.point(to.x, to.y, to.z), blend)
		points.append(at)
	for i: int in 2:
		var to: Dictionary = newer.fighters[i]
		var from: Dictionary = older.fighters[i]
		var at: Vector3 = points[i]
		var yaw: float = -lerp_angle(Units.radians(from.facing), Units.radians(to.facing), blend)
		var body := Transform3D(Basis(Vector3.UP, yaw), at)
		var shape: Dictionary = _walking(i, int(older.tick), int(newer.tick), blend, body)
		# What an attack in the air is aimed at: the opponent's chest.
		shape.chest = body.affine_inverse() * (points[1 - i]
				+ Vector3.UP * CHEST * float(_rules.fighters[1 - i].height) / Units.METER)
		_bodies[i].position = at
		_bodies[i].rotation.y = yaw
		# Nothing moves in a hit's freeze, so nothing is drawn moving either.
		var into: float = -1.0 + (0.0 if int(newer.freeze) > 0 else blend)
		_bodies[i].call("pose", to, _rules, float(to.action_tick) + into, float(to.attack_tick) + into,
				shape)
		if _models[i] != null:
			_models[i].position = at
			_models[i].rotation.y = yaw
			_models[i].follow(_bodies[i].call("joints"), to, {} if to.attack == "" \
					else _rules.fighters[i].moves[to.attack], float(newer.tick) + into,
					float(to.attack_tick) + into, shape.chest)
		debug.call("show_fighter", i, at, yaw, to)
	var view: float = lerp_angle(Units.radians(older.view), Units.radians(newer.view), blend)
	_camera.call("frame", points[0], points[1], view * Units.TURN / TAU)
	arena.face(_camera.transform)


# The gait between the two states, with its feet brought into the body's space.
func _walking(i: int, older: int, newer: int, blend: float, body: Transform3D) -> Dictionary:
	var to: Dictionary = _gaits[i].record(newer)
	if not to.has("feet"):
		return {"entry": to.entry} if to.has("entry") else {}
	var from: Dictionary = _gaits[i].record(older)
	if not from.has("feet"):
		from = to
	var feet: Array[Vector3] = []
	for foot: int in 2:
		var at: Vector3 = (from.feet[foot] as Vector3).lerp(to.feet[foot], blend)
		feet.append(body.affine_inverse() * at)
	return {"feet": feet, "hip": lerpf(from.hip, to.hip, blend),
			"lean": lerpf(from.lean, to.lean, blend),
			"tilt": lerpf(from.get("tilt", 0.0), to.get("tilt", 0.0), blend),
			"drag": lerpf(from.get("drag", 0.0), to.get("drag", 0.0), blend),
			"way": body.basis.inverse() * (to.get("way", Vector3.ZERO) as Vector3)}
