# Body cylinders, facing and the current action and tick, drawn on request.
extends Node3D

const Shapes := preload("res://view/shapes.gd")

var _bodies: Array[Node3D] = []
var _cylinders: Array[MeshInstance3D] = []
var _labels: Array[Label3D] = []
var _heights: Array[float] = []
var _duck_height: float = 1.0


func build(radius: float, heights: Array[float], duck_height: float) -> void:
	_heights = heights
	_duck_height = duck_height
	for i: int in heights.size():
		var body: Node3D = Shapes.joint(self, Vector3.ZERO)
		var shell: Material = Shapes.material(Color(1.0, 1.0, 0.3, 0.16))
		_cylinders.append(Shapes.cylinder(body, radius, 1.0, shell, Vector3.ZERO))
		Shapes.box(body, Vector3(0.9, 0.03, 0.03), Shapes.material(Color(1.0, 0.3, 0.2), 1.0),
				Vector3(0.45, 0.02, 0.0))
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font_size = 48
		label.pixel_size = 0.0035
		label.outline_size = 12
		add_child(label)
		_bodies.append(body)
		_labels.append(label)


func show_fighter(index: int, at: Vector3, yaw: float, fighter: Dictionary) -> void:
	var tall: float = _duck_height if fighter.action == "duck" else _heights[index]
	_bodies[index].position = at
	_bodies[index].rotation.y = yaw
	_cylinders[index].scale.y = tall
	_cylinders[index].position.y = tall * 0.5
	_labels[index].position = at + Vector3.UP * (_heights[index] + 0.35)
	_labels[index].text = "%s %d" % [fighter.action, fighter.action_tick]
