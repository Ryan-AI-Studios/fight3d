# A simple jointed body built in code. Its front is local +x: a light visor,
# a chest plate and the toes point that way.
extends Node3D

const Shapes := preload("res://view/shapes.gd")

var _height: float = 1.75
var _duck_height: float = 1.0
var _leg: float = 0.0
var _trunk: float = 0.0
var _hips: Node3D
var _spine: Node3D
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []


func build(height: float, duck_height: float, color: Color) -> void:
	_height = height
	_duck_height = duck_height
	_leg = height * 0.47
	_trunk = height * 0.33
	var body: Material = Shapes.material(color)
	var limb: Material = Shapes.material(color.darkened(0.35))
	var skin: Material = Shapes.material(Color(0.82, 0.68, 0.55))
	var front: Material = Shapes.material(Color(1.0, 0.95, 0.8), 0.6)
	_hips = Shapes.joint(self, Vector3(0.0, _leg, 0.0))
	_spine = Shapes.joint(_hips, Vector3.ZERO)
	Shapes.capsule(_spine, height * 0.085, _trunk, body, Vector3(0.0, _trunk * 0.5, 0.0))
	Shapes.box(_spine, Vector3(0.04, _trunk * 0.45, height * 0.09), front,
			Vector3(height * 0.085, _trunk * 0.65, 0.0))
	var head: float = height * 0.075
	var neck: float = height - _leg - _trunk - head
	Shapes.cylinder(_spine, head * 0.4, neck, skin, Vector3(0.0, _trunk + neck * 0.5 - 0.02, 0.0))
	var ball := SphereMesh.new()
	ball.radius = head
	ball.height = head * 2.0
	Shapes.add(_spine, ball, skin, Vector3(0.0, _trunk + neck, 0.0))
	Shapes.box(_spine, Vector3(0.07, 0.05, head * 1.5), front, Vector3(head, _trunk + neck, 0.0))
	for side: float in [-1.0, 1.0]:
		var thigh: Node3D = Shapes.joint(_hips, Vector3(0.0, 0.0, side * height * 0.06))
		Shapes.capsule(thigh, height * 0.045, _leg * 0.55, limb, Vector3(0.0, -_leg * 0.25, 0.0))
		var shin: Node3D = Shapes.joint(thigh, Vector3(0.0, -_leg * 0.5, 0.0))
		Shapes.capsule(shin, height * 0.038, _leg * 0.55, limb, Vector3(0.0, -_leg * 0.25, 0.0))
		Shapes.box(shin, Vector3(height * 0.13, height * 0.035, height * 0.06), body,
				Vector3(height * 0.03, -_leg * 0.48, 0.0))
		var shoulder: Node3D = Shapes.joint(_spine, Vector3(0.0, _trunk * 0.85, side * height * 0.12))
		Shapes.capsule(shoulder, height * 0.033, height * 0.2, body, Vector3(0.0, -height * 0.085, 0.0))
		var elbow: Node3D = Shapes.joint(shoulder, Vector3(0.0, -height * 0.17, 0.0))
		Shapes.capsule(elbow, height * 0.028, height * 0.2, limb, Vector3(0.0, -height * 0.085, 0.0))
		_thighs.append(thigh)
		_shins.append(shin)
		_shoulders.append(shoulder)
		_elbows.append(elbow)


## time is the action tick with the fraction between ticks.
func pose(action: String, time: float, air_ticks: int) -> void:
	# [hip bend, knee bend] per leg, [shoulder, elbow] per arm, forward lean.
	var legs: Array[Vector2] = [Vector2(0.25, -0.35), Vector2(-0.1, -0.25)]
	var arms: Array[Vector2] = [Vector2(0.5, 1.2), Vector2(0.3, 1.3)]
	var lean: float = 0.08
	var hip: float = _leg * 0.97
	match action:
		"step", "run":
			var swing: float = sin(time * (0.42 if action == "run" else 0.2)) * 0.7
			legs = [Vector2(swing, -0.3 - maxf(-swing, 0.0)), Vector2(-swing, -0.3 - maxf(swing, 0.0))]
			arms = [Vector2(-swing * 0.8, 1.2), Vector2(swing * 0.8, 1.2)]
			lean = 0.18 if action == "run" else 0.1
		"guard", "duck":
			arms = [Vector2(1.0, 1.9), Vector2(0.9, 2.0)]
		"takeoff", "land":
			legs = [Vector2(0.7, -1.3), Vector2(0.6, -1.2)]
			hip = _leg * 0.78
			lean = 0.25
		"air":
			var rise: float = sin(PI * clampf(time / float(air_ticks + 1), 0.0, 1.0))
			legs = [Vector2(1.3 * rise, -1.9 * rise), Vector2(0.6 * rise, -1.4 * rise)]
			arms = [Vector2(1.6, 0.5), Vector2(-0.4, 0.8)]
	if action == "duck":
		lean = 0.6
		hip = maxf(_duck_height - (_height - _leg) * cos(lean), _leg * 0.25)
		var bend: float = acos(clampf(hip / _leg, 0.0, 1.0))
		legs = [Vector2(bend, -2.0 * bend), Vector2(bend, -2.0 * bend)]
	_hips.position.y = hip
	_spine.rotation.z = -lean
	for i: int in 2:
		_thighs[i].rotation.z = legs[i].x
		_shins[i].rotation.z = legs[i].y
		_shoulders[i].rotation.z = arms[i].x
		_elbows[i].rotation.z = arms[i].y
