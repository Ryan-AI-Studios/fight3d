# The soft light on a palm while a beam pours from it: white in the middle,
# falling off in the fighter's color, and small enough to see the hand by.
extends MeshInstance3D

const SIZE: float = 0.3

var _gradient := Gradient.new()
var _color := Color.TRANSPARENT


func _init() -> void:
	var shape := QuadMesh.new()
	shape.size = Vector2.ONE * SIZE
	mesh = shape
	var texture := GradientTexture2D.new()
	texture.gradient = _gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_texture = texture
	material.render_priority = 5
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func show_at(at: Vector3, color: Color) -> void:
	if color != _color:
		_color = color
		var hot := Color(1.0, 1.0, 1.0, 0.95)
		_gradient.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 1.0])
		_gradient.colors = PackedColorArray([hot, Color(color.lerp(Color.WHITE, 0.6), 0.75),
				Color(color, 0.4), Color(color, 0.0)])
	position = at
	visible = true
