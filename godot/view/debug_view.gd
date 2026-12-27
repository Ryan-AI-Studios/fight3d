# Body cylinders, facing, the current action and tick, and the shapes of attacks
# while they are live, drawn on request from the simulation's own shapes.
extends Node3D

const Shapes := preload("res://view/shapes.gd")
const Units := preload("res://view/units.gd")
const AttackShapes := preload("res://sim/shapes.gd")
const Contact := preload("res://sim/contact.gd")
const Attacks := preload("res://sim/attacks.gd")

## The height a shape is drawn at, by the attack's height.
const LEVELS: Dictionary = {"high": 1.45, "mid": 1.0, "low": 0.15}

var _rules: Dictionary
var _bodies: Array[Node3D] = []
var _cylinders: Array[MeshInstance3D] = []
var _labels: Array[Label3D] = []
var _heights: Array[float] = []
var _lines: Array[MeshInstance3D] = []


func build(rules: Dictionary, heights: Array[float]) -> void:
	_rules = rules
	_heights = heights
	var radius: float = float(rules.movement.body_radius) / Units.METER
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
		var line := MeshInstance3D.new()
		line.mesh = ImmediateMesh.new()
		line.material_override = Shapes.material(Color(1.0, 0.25, 0.2, 0.45))
		add_child(line)
		_lines.append(line)


func show_fighter(index: int, at: Vector3, yaw: float, fighter: Dictionary) -> void:
	var tall: float = float(_rules.movement.duck_height) / Units.METER \
			if Contact.is_ducking(fighter, _rules) else _heights[index]
	_bodies[index].position = at
	_bodies[index].rotation.y = yaw
	_cylinders[index].scale.y = tall
	_cylinders[index].position.y = tall * 0.5
	_labels[index].position = at + Vector3.UP * (_heights[index] + 0.35)
	var move: String = " " + String(fighter.attack) if fighter.attack != "" else ""
	var tick: int = fighter.attack_tick if fighter.attack != "" else fighter.action_tick
	_labels[index].text = "%s%s %d" % [fighter.action, move, tick]
	_shape(_lines[index], at, yaw, fighter)


# A filled outline, flat at the attack's height.
func _shape(node: MeshInstance3D, at: Vector3, yaw: float, fighter: Dictionary) -> void:
	var mesh := node.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if fighter.attack == "" or not Contact.is_live(fighter, _rules):
		return
	var move: Dictionary = Attacks.move_of(fighter, _rules)
	var points: Array = AttackShapes.outline(move.kind, move.reach, move.cover)
	node.position = Vector3(at.x, at.y + float(LEVELS[move.height]), at.z)
	node.rotation.y = yaw
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(1, points.size() - 1):
		for point: Array in [points[0], points[i], points[i + 1]]:
			mesh.surface_add_vertex(Units.point(point[0], 0.0, point[1]))
	mesh.surface_end()
