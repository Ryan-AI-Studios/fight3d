# A stand-in body in the fighter shaders, with a simple sword or staff and the
# few poses the effects need to be judged against.
extends Node3D

const StandIn := preload("res://view/stand_in.gd")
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
	_body.build(tall, 1.0, Color.WHITE)
	_wrist = Node3D.new()
	_hand().add_child(_wrist)
	_wrist.position = Vector3(0.0, -tall * 0.17, 0.0)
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


func _hand() -> Node3D:
	var elbows: Variant = _body.get("_elbows")
	return elbows[1] if elbows is Array and elbows.size() == 2 else _body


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
	_body.pose("guard", 0.0, 1)
	var shoulder: float = 0.55
	var elbow: float = 1.05
	var wrist: float = -0.75
	var lean: float = 0.08
	if swing_time >= 0.0 and swing_time < WINDUP + LIVE + RECOVER:
		if swing_time < WINDUP:
			var t: float = smoothstep(0.0, 1.0, swing_time / WINDUP)
			shoulder = lerpf(shoulder, 2.75, t)
			elbow = lerpf(elbow, 0.55, t)
			wrist = lerpf(wrist, -0.2, t)
			lean = lerpf(lean, -0.12, t)
		elif swing_time < WINDUP + LIVE:
			var t: float = (swing_time - WINDUP) / LIVE
			t = 1.0 - pow(1.0 - t, 2.0)
			shoulder = lerpf(2.75, 0.65, t)
			elbow = lerpf(0.55, 0.2, t)
			wrist = lerpf(-0.2, -1.45, t)
			lean = lerpf(-0.12, 0.34, t)
		else:
			var t: float = smoothstep(0.0, 1.0, (swing_time - WINDUP - LIVE - 0.12) / (RECOVER - 0.12))
			shoulder = lerpf(0.65, shoulder, t)
			elbow = lerpf(0.2, elbow, t)
			wrist = lerpf(-1.45, wrist, t)
			lean = lerpf(0.34, lean, t)
	var swinging: bool = swing_time >= 0.0 and swing_time < WINDUP + LIVE + RECOVER
	var yaw: float = 0.0
	if sweep and swinging:
		# The arm stays level and turns about the upright axis instead.
		var cut: float = clampf((swing_time - WINDUP) / LIVE, 0.0, 1.0)
		yaw = lerpf(1.9, -1.6, 1.0 - pow(1.0 - cut, 2.0))
		shoulder = 1.45
		elbow = 0.1
		wrist = -1.55
		lean = 0.15
	var shoulders: Variant = _body.get("_shoulders")
	var spine: Variant = _body.get("_spine")
	if shoulders is Array and shoulders.size() == 2:
		(shoulders[1] as Node3D).rotation = Vector3(0.0, yaw, shoulder)
		(_hand()).rotation.z = elbow
	if spine is Node3D:
		(spine as Node3D).rotation.z = -lean
	_wrist.rotation.z = wrist
