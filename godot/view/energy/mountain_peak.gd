# A grey peak of five ridges that stand like fingers, with jade in its cracks.
# Its foot is at its own origin.
extends Node3D

const Shapes := preload("res://view/shapes.gd")

## Each finger: where its foot is, how high, how thick and how far it leans in.
const FINGERS: Array = [[Vector3(-1.05, 0.0, 0.35), 1.7, 0.55, 0.22],
		[Vector3(-0.55, 0.0, -0.45), 2.5, 0.62, 0.1], [Vector3(0.1, 0.0, 0.3), 3.0, 0.7, 0.0],
		[Vector3(0.7, 0.0, -0.35), 2.4, 0.6, -0.1], [Vector3(1.15, 0.0, 0.3), 1.6, 0.5, -0.24]]
const STONE := Color(0.4, 0.42, 0.42)
const JADE := Color(0.2, 0.85, 0.6)

var _stone := StandardMaterial3D.new()
var _jade := StandardMaterial3D.new()


func _init() -> void:
	_stone.albedo_color = STONE
	_stone.roughness = 1.0
	_jade.albedo_color = JADE
	_jade.emission_enabled = true
	_jade.emission = JADE
	_jade.emission_energy_multiplier = 0.55
	for i: int in FINGERS.size():
		var at: Vector3 = FINGERS[i][0]
		var high: float = FINGERS[i][1]
		var wide: float = FINGERS[i][2]
		var finger := Node3D.new()
		finger.position = at
		finger.rotation = Vector3(0.0, i * 1.3, -float(FINGERS[i][3]))
		add_child(finger)
		var rock: MeshInstance3D = _cone(finger, wide, wide * 0.42, high * 0.72, high * 0.36)
		rock.material_override = _stone
		var tip: MeshInstance3D = _cone(finger, wide * 0.42, 0.06, high * 0.3, high * 0.87)
		tip.material_override = _stone
		# Thin cracks zigzagging up its sides, on the rock.
		var slope: float = atan2(wide * 0.58, high * 0.72)
		for k: int in 3:
			var turn: float = k * 2.1 + i
			var out := Vector3(cos(turn), 0.0, sin(turn))
			for part: int in 3:
				var up: float = high * (0.1 + 0.1 * k + 0.12 * part)
				var at_rock: float = lerpf(wide, wide * 0.42, up / (high * 0.72))
				var side: Vector3 = Vector3(-out.z, 0.0, out.x) * (0.05 if part % 2 == 0 else -0.05)
				var crack: MeshInstance3D = Shapes.box(finger, Vector3(0.03, high * 0.13, 0.03), _jade,
						out * at_rock * 0.97 + Vector3.UP * up + side)
				crack.basis = Basis(Vector3(-out.z, 0.0, out.x), slope) \
						* Basis(out, 0.5 if part % 2 == 0 else -0.5)
	# What joins them underneath.
	var base: MeshInstance3D = _cone(self, 1.5, 1.05, 0.6, 0.32)
	base.material_override = _stone
	# Torn from the earth: it comes to rags underneath.
	for i: int in 7:
		var angle: float = i * 0.9
		var out: float = 0.0 if i == 0 else 0.85
		var low: MeshInstance3D = _cone(self, 0.05, 0.7 if i == 0 else 0.45, 1.0 if i == 0 else 0.55,
				-0.45 if i == 0 else -0.24)
		low.position += Vector3(cos(angle) * out, 0.0, sin(angle) * out)
		low.material_override = _stone


func _cone(parent: Node3D, low: float, high: float, tall: float, at: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = low
	mesh.top_radius = high
	mesh.height = tall
	mesh.radial_segments = 7
	mesh.rings = 1
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position.y = at
	parent.add_child(node)
	return node


## 1 is solid, 0 gone.
func fade(amount: float) -> void:
	for paint: StandardMaterial3D in [_stone, _jade]:
		# The jade goes first, or its lines hang in the air.
		paint.albedo_color.a = amount if paint == _stone else amount * amount * amount
		paint.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if amount >= 1.0 \
				else BaseMaterial3D.TRANSPARENCY_ALPHA
