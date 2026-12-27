# Draws between two finished states. It never writes to the simulation.
extends Node3D

const Units := preload("res://view/units.gd")
const ArenaView := preload("res://view/arena_view.gd")
const StandIn := preload("res://view/stand_in.gd")
const FightCamera := preload("res://view/fight_camera.gd")
const DebugView := preload("res://view/debug_view.gd")

## Two shades of Itsuki's blue, told apart at a glance.
const COLORS: Array[Color] = [Color(0.1, 0.24, 0.8), Color(0.25, 0.68, 0.9)]

var debug: Node3D
var _rules: Dictionary
var _bodies: Array[Node3D] = []
var _camera: Camera3D


func build(rules: Dictionary) -> void:
	_rules = rules
	var arena := ArenaView.new()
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
	_camera = FightCamera.new()
	add_child(_camera)
	debug = DebugView.new()
	add_child(debug)
	debug.build(rules, heights)
	debug.visible = false


## blend runs from 0 at the older state to 1 at the newer one.
func draw_between(older: Dictionary, newer: Dictionary, blend: float) -> void:
	var points: Array[Vector3] = []
	for i: int in 2:
		var from: Dictionary = older.fighters[i]
		var to: Dictionary = newer.fighters[i]
		var at: Vector3 = Units.point(from.x, from.y, from.z).lerp(Units.point(to.x, to.y, to.z), blend)
		var yaw: float = -lerp_angle(Units.radians(from.facing), Units.radians(to.facing), blend)
		points.append(at)
		_bodies[i].position = at
		_bodies[i].rotation.y = yaw
		var tick: int = to.attack_tick if to.attack != "" else to.action_tick
		# Nothing moves in a hit's freeze, so nothing is drawn moving either.
		var time: float = float(tick) - 1.0 + (0.0 if int(newer.freeze) > 0 else blend)
		_bodies[i].call("pose", to, _rules, time)
		debug.call("show_fighter", i, at, yaw, to)
	var view: float = lerp_angle(Units.radians(older.view), Units.radians(newer.view), blend)
	_camera.call("frame", points[0], points[1], view * Units.TURN / TAU)
