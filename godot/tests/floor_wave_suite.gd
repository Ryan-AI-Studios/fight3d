# The wave on the floor: a launch's keeps the fighter's color, a slam's is faint
# and dust colored, and a plain knockdown has none.
extends RefCounted

const Effects := preload("res://view/effects/effects.gd")

const FIGHTER := Color(0.1, 0.4, 0.9)
const DUST := Color(0.55, 0.5, 0.45)


func run(t: RefCounted) -> void:
	t.equal(_waves("knockdown", true).size(), 0, "a plain knockdown draws no wave")
	var launch: Array = _waves("launch", true)
	t.ok(launch.size() == 1 and _of(launch[0], "pale", 1.0) < 0.3 and _color(launch[0]) == FIGHTER,
			"a launch's wave is in the fighter's color")
	var slam: Array = _waves("knockdown", false)
	t.ok(slam.size() == 1 and _of(slam[0], "dense", 1.0) < 0.3 and _of(slam[0], "pale", 1.0) == 0.0
			and _color(slam[0]) == DUST, "a slam's is faint, dust colored and not paled")


static func _of(material: ShaderMaterial, name: String, unset: float) -> float:
	var value: Variant = material.get_shader_parameter(name)
	return unset if value == null else float(value)


static func _color(material: ShaderMaterial) -> Color:
	return material.get_shader_parameter("color")


# The materials of the flat rings one blow draws. dusted is false under a slam.
func _waves(kind: String, dusted: bool) -> Array:
	var effects := Effects.new()
	effects.hits.floor_dust = dusted
	effects.play({"kind": kind, "strength": 0.9, "position": Vector3.UP, "direction": Vector3.RIGHT,
			"color": FIGHTER})
	var found: Array = []
	for layer: RefCounted in effects.layers._pools["ring"]:
		if layer.active and layer.material.get_shader_parameter("flat_ground") == true \
				and int(layer.material.get_shader_parameter("style")) < 2:
			found.append(layer.material)
	effects.free()
	return found
