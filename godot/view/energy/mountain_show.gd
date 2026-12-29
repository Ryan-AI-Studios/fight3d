# What is drawn over Five Finger Mountain's held scene: the sky, the staff he
# rides, the peak under him and what its landing throws up. All of it comes
# from how far the scene has got.
extends Node3D

const Ultimate := preload("res://view/energy/ultimate_scene.gd")
const Scene := preload("res://view/energy/mountain_scene.gd")
const Effects := preload("res://view/effects/effects.gd")
const Peak := preload("res://view/energy/mountain_peak.gd")
const InkSky := preload("res://view/energy/mountain_sky.gd")
const Impact := preload("res://view/energy/mountain_impact.gd")
const StoneStaff := preload("res://view/energy/stone_staff.gd")

## The dark wrap at the hands, which does not grow with the staff.
const WRAP := Color(0.05, 0.035, 0.03)

## The clouds that hang across the ridges: shape, mirrored, where from the
## peak's foot (x across, y up, z toward who looks) and how big.
const DRIFTING: Array = [[1, false, Vector3(-1.75, 0.5, 1.5), 1.9], [0, true, Vector3(1.75, 1.05, 1.3), 1.35],
		[2, false, Vector3(0.8, -0.15, 1.7), 1.15]]

var _clouds: Array[MeshInstance3D] = []
var _sky := InkSky.new()
var _peak := Peak.new()
var _column := StoneStaff.new()
var _wrap := MeshInstance3D.new()
var _impact := Impact.new()
var _playing: bool = false
var _shaken: bool = false


func _init() -> void:
	add_child(_sky)
	add_child(_peak)
	add_child(_column)
	for entry: Array in DRIFTING:
		_clouds.append(InkSky.card(entry[0], entry[1]))
		add_child(_clouds.back())
	var band := CylinderMesh.new()
	band.top_radius = 0.026
	band.bottom_radius = 0.026
	band.height = 0.4
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = WRAP
	_wrap.mesh = band
	_wrap.material_override = cloth
	add_child(_wrap)
	add_child(_impact)
	visible = false


func draw(state: Dictionary, rules: Dictionary, blend: float, effects: Effects) -> void:
	var t: float = Ultimate.time(state, rules, blend)
	if not _playing:
		_playing = true
		_shaken = false
		effects.stop_trails()
	visible = true
	var spots: Dictionary = Scene.places(state, rules)
	var ride: Dictionary = Scene.path(t, spots)
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var view: Basis = camera.global_basis if camera != null else Basis.IDENTITY
	var right := Vector3(view.x.x, 0.0, view.x.z).normalized()
	var turned := Basis(right, Vector3.UP, right.cross(Vector3.UP))
	var swell: float = ride.swell
	_peak.visible = swell > 0.01
	_peak.basis = turned.scaled(Vector3.ONE * maxf(swell, 0.01))
	_peak.position = (ride.foot as Vector3) \
			- turned * Vector3(Peak.SEAT.x, 0.0, Peak.SEAT.z) * swell
	# Across the ridges only while the peak hangs.
	var hung: float = smoothstep(0.35, 0.9, swell) * (1.0 - smoothstep(float(Scene.DROP) - 6.0,
			float(Scene.DROP) + 8.0, t))
	for i: int in _clouds.size():
		var where: Vector3 = DRIFTING[i][2]
		var cloud: MeshInstance3D = _clouds[i]
		cloud.visible = hung > 0.0
		cloud.basis = turned.scaled(Vector3.ONE * float(DRIFTING[i][3]) * maxf(swell, 0.01))
		cloud.position = (ride.foot as Vector3) + turned * (where * swell)
		(cloud.material_override as ShaderMaterial).set_shader_parameter("amount", hung)
	(_peak.material_override as ShaderMaterial).set_shader_parameter("grounded",
			smoothstep(float(Scene.LAND) - 14.0, float(Scene.LAND), t))
	var column: Array = ride.column
	_column.visible = false
	if not column.is_empty():
		_column.span(column[0], column[1], column[2], 0.45 * swell)
	# The grown column also thins to nothing as he lets go of it.
	_wrap.visible = not column.is_empty() and swell < 0.03 and float(column[2]) < 0.03
	if _wrap.visible:
		_wrap.position = (column[0] as Vector3) + Vector3.UP * 0.95
	var bled: float = smoothstep(float(Scene.GROW), float(Scene.GROW) + 80.0, t)
	var ahead: Vector3 = -view.z
	# Where the staff's tip is seen against the sky, from the camera.
	var tip: Vector3 = ride.seat
	if camera != null:
		tip = camera.global_position + (tip - camera.global_position).normalized() * 45.0
	_sky.show_at(spots.to, tip, bled * bled * 2.6 + bled * 0.9,
			1.0 - smoothstep(float(Scene.RING) + 6.0, float(Scene.DOWN) + 20.0, t),
			atan2(ahead.z, ahead.x), effects.reduced_flash)
	_impact.show_at(t - Scene.RING, float(Scene.RING - Scene.LAND), spots.to)
	if t >= float(Scene.LAND) and t < float(Scene.RING) + 6.0 and not _shaken:
		_shaken = true
		# Slight: more would flash, with the dark rock over the pale paper.
		effects.screen.shake(0.08)


func stop(_effects: Effects) -> void:
	if _playing:
		clear()


func clear() -> void:
	_playing = false
	visible = false
