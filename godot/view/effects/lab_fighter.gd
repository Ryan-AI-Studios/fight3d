# A stand-in body in the fighter shaders, with a simple sword or staff and the
# few poses the effects need to be judged against.
extends Node3D

const StandIn := preload("res://view/stand_in.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const FighterPaint := preload("res://view/effects/fighter_paint.gd")

const WINDUP: float = 0.22
const LIVE: float = 0.1
const RECOVER: float = 0.4

var height: float = 1.75
var staff: bool = false
## A level cut from the far side across to the near side, not an overhead one.
var sweep: bool = false
## How lit the marked areas are.
var energy: float = 0.0
var style: int = 0
var blade_inner: Node3D
var blade_outer: Node3D
var _body: StandIn
var _wrist: Node3D
var _materials: Array[ShaderMaterial] = []
var _parts: Array[MeshInstance3D] = []
var _colors: Array[Color] = []
var _marks: Array[float] = []


func build(tall: float, has_staff: bool) -> void:
	height = tall
	staff = has_staff
	_body = StandIn.new()
	add_child(_body)
	_body.build(tall, Color.WHITE)
	# The stand-in's own sword gives way to the lab's, which has a glowing edge.
	var held := _body.get("_sword") as Node3D
	for part: Node in held.get_children():
		(part as Node3D).visible = false
	_wrist = Node3D.new()
	held.add_child(_wrist)
	_collect(_body)
	blade_inner = Node3D.new()
	blade_outer = Node3D.new()
	_wrist.add_child(blade_inner)
	_wrist.add_child(blade_outer)
	# Both weapons lie along the wrist's +x.
	if staff:
		_rod(Vector3(0.12, 0.0, 0.0), Vector3(1.75, 0.045, 0.045), Color(0.33, 0.24, 0.15), 0.0)
		for end: float in [-0.7, 0.94]:
			_rod(Vector3(end, 0.0, 0.0), Vector3(0.16, 0.062, 0.062), Color(0.55, 0.6, 0.55), 1.0)
		blade_inner.position = Vector3(0.35, 0.0, 0.0)
		blade_outer.position = Vector3(1.05, 0.0, 0.0)
	else:
		_rod(Vector3(0.0, 0.0, 0.0), Vector3(0.28, 0.04, 0.035), Color(0.07, 0.07, 0.09), 0.0)
		_rod(Vector3(0.15, 0.0, 0.0), Vector3(0.02, 0.11, 0.08), Color(0.45, 0.4, 0.3), 0.0)
		_rod(Vector3(0.6, 0.0, 0.0), Vector3(0.88, 0.045, 0.014), Color(0.72, 0.76, 0.82), 0.0)
		_rod(Vector3(0.6, -0.022, 0.0), Vector3(0.88, 0.008, 0.018), Color(0.8, 0.85, 0.9), 1.0)
		blade_inner.position = Vector3(0.28, 0.0, 0.0)
		blade_outer.position = Vector3(1.04, 0.0, 0.0)


func _rod(at: Vector3, size: Vector3, color: Color, mark: float) -> void:
	var mesh: PrimitiveMesh
	if staff:
		var round_rod := CylinderMesh.new()
		round_rod.top_radius = size.y * 0.5
		round_rod.bottom_radius = size.y * 0.5
		round_rod.height = size.x
		mesh = round_rod
	else:
		var flat := BoxMesh.new()
		flat.size = size
		mesh = flat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	if staff:
		node.rotation.z = PI * 0.5
	_wrist.add_child(node)
	_parts.append(node)
	_colors.append(color)
	_marks.append(mark)


## Remembers every body mesh with its stand-in color.
func _collect(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := (node as MeshInstance3D).mesh as PrimitiveMesh
		var paint := (mesh.material if mesh != null else null) as StandardMaterial3D
		var color: Color = paint.albedo_color if paint != null else Color.WHITE
		# The stand-in's body is white here, so it can take any clothing color.
		var glows: float = 1.0 if paint != null and paint.emission_enabled else 0.0
		_parts.append(node)
		_colors.append(color)
		_marks.append(glows)
	for child: Node in node.get_children():
		_collect(child)


func dress(new_style: int, signature: Color) -> void:
	style = new_style
	var cloth: Color = signature.darkened(0.3).lerp(Color(0.3, 0.3, 0.34), 0.35)
	_materials.clear()
	for i: int in _parts.size():
		var color: Color = _colors[i]
		var marked: bool = _marks[i] > 0.0
		if color.r > 0.99 and color.g > 0.99 and color.b > 0.99:
			color = cloth
		elif absf(color.r - color.g) < 0.01 and absf(color.g - color.b) < 0.01 and color.r > 0.6:
			color = cloth.darkened(0.4)
		if marked and _colors[i].r > 0.99 and _colors[i].b < 0.9:
			color = signature.lerp(Color(0.8, 0.8, 0.8), 0.45)
		var material: ShaderMaterial = FighterPaint.make(style, FighterPaint.solid(color),
				FighterPaint.packed(0.8 if marked or color == cloth else 0.25, 1.0 if marked else 0.0),
				signature)
		_materials.append(material)
		_parts[i].material_override = material
	set_energy(0.25)


func set_energy(amount: float) -> void:
	energy = amount
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter("energy", amount)


## Seconds since a swing began; negative or past its end is the guard stance.
func pose(swing_time: float) -> void:
	var shape: Dictionary = AttackPose.guard(height)
	shape.merge({"tip": 0.0, "lift": 0.0, "spin": 0.0})
	if swing_time >= 0.0 and swing_time < WINDUP + LIVE + RECOVER:
		_swing_pose(shape, swing_time)
	_body.call("_apply", shape, 1.0)


## Raise, cut, return. The blade turns through an angle so its tip draws an arc:
## upright for an overhead cut, level for a sweep from the far side to the near.
func _swing_pose(shape: Dictionary, time: float) -> void:
	var rest: Vector3 = shape.hand
	var guard_angle: float = atan2((shape.blade as Vector3).y, (shape.blade as Vector3).x)
	var raised: float = 1.9 if sweep else 2.3
	var finished: float = -1.6 if sweep else -0.7
	var angle: float
	var lean: float
	# 0 at the guard hand, 1 where the hand follows the cut.
	var out: float = 1.0
	if time < WINDUP:
		var t: float = smoothstep(0.0, 1.0, time / WINDUP)
		angle = lerpf(0.0 if sweep else guard_angle, raised, t)
		lean = lerpf(0.08, -0.12, t)
		out = t
	elif time < WINDUP + LIVE:
		var t: float = 1.0 - pow(1.0 - (time - WINDUP) / LIVE, 2.0)
		angle = lerpf(raised, finished, t)
		lean = lerpf(-0.12, 0.34, t)
	else:
		var t: float = smoothstep(0.0, 1.0, (time - WINDUP - LIVE - 0.12) / (RECOVER - 0.12))
		angle = lerpf(finished, 0.0 if sweep else guard_angle, t)
		lean = lerpf(0.34, 0.08, t)
		out = 1.0 - t
	var direction := Vector3(cos(angle), 0.0, -sin(angle)) if sweep else Vector3(cos(angle), sin(angle), 0.0)
	var shoulder := Vector3(0.0, height * 0.72, 0.08)
	shape.hand = rest.lerp(shoulder + direction * height * 0.24, out)
	shape.blade = direction
	shape.lean = 0.15 if sweep else lean
