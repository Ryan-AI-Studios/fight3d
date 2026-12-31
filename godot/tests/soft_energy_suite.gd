# Energy shapes have soft edges and no border: a stroke and the beam's lane thin
# to nothing at their sides, the lane stays inside the width that hits, and no
# beam, ball or flash draws a dark line round itself.
extends RefCounted

const Flat := preload("res://view/energy/flat.gd")
const Team := preload("res://view/model/team.gd")
const ModelFighter := preload("res://view/model/model_fighter.gd")

const SHADERS: Array[String] = ["beam", "orb", "flash"]


func run(t: RefCounted) -> void:
	var shape := Flat.new()
	shape.stroke(Vector3.LEFT, Vector3.RIGHT, 0.2, Vector3.BACK)
	var reach: float = 0.0
	var edge: float = 0.0
	for i: int in shape._points.size():
		reach = maxf(reach, absf(shape._points[i].y))
		if absf(shape._points[i].y) > 0.1:
			edge = maxf(edge, shape._amounts[i])
	t.ok(reach > 0.1 and edge == 0.0, "a stroke is gone at its sides")
	shape.flush()
	shape.lane(Vector3.ZERO, Vector3.RIGHT * 3.0, Vector3.BACK * 0.5, 0.09)
	var widest: float = 0.0
	var at_edge: float = 0.0
	for i: int in shape._points.size():
		widest = maxf(widest, absf(shape._points[i].z))
		if absf(shape._points[i].z) > 0.49:
			at_edge = maxf(at_edge, shape._amounts[i])
	t.ok(is_equal_approx(widest, 0.5) and at_edge == 0.0, "a lane ends soft at the width that hits")
	shape.free()
	for name: String in SHADERS:
		var code: String = (load("res://view/effects/shaders/%s.gdshader" % name) as Shader).code
		t.ok(not code.contains("vec3(0.00"), "%s draws no dark line" % name)
	_glow(t)


# A fighter using Energy glows softly, brighter at the hand that charges; the
# stone copy keeps its line.
func _glow(t: RefCounted) -> void:
	var body := ShaderMaterial.new()
	var lines: Array[Array] = Team.dress({"Cloth": body}, Color.BLUE, 0, false)
	var glow := (lines[0][1] as ShaderMaterial).next_pass as ShaderMaterial
	var outer := glow.next_pass as ShaderMaterial
	t.ok(outer != null and float(outer.get_shader_parameter("width")) > float(glow.get_shader_parameter("width")) \
			and float(outer.get_shader_parameter("amount")) < float(glow.get_shader_parameter("amount")),
			"a fighter's Energy fades outward")
	var jade: Array[Array] = Team.dress({"Cloth": ShaderMaterial.new(), "Staff": ShaderMaterial.new()},
			Color.GREEN, 0, false)
	var his := (jade[0][1] as ShaderMaterial).next_pass as ShaderMaterial
	t.ok(float(his.get_shader_parameter("amount")) > float(glow.get_shader_parameter("amount")) * 1.3,
			"the staff fighter's jade glows about a third stronger")
	Team.hand(lines, Vector3.ONE, true)
	t.equal(glow.get_shader_parameter("held"), 1.0, "brighter at the hand that charges")
	var near := ModelFighter.new()
	var bones := Skeleton3D.new()
	bones.add_bone("WeaponL")
	near.rig = ModelFighter.Rig.new(bones, 1.0)
	near._outlines = lines
	(Engine.get_main_loop() as SceneTree).root.add_child(near)
	near.energy(1.0, true, ModelFighter.SCENE_GLOW)
	t.ok(float(glow.get_shader_parameter("show")) < 1.0, "quieter in a scene's near camera")
	near.free()
	bones.free()
	var stone := ShaderMaterial.new()
	var ring: Array[ShaderMaterial] = Team.ring({"Cloth": stone}, 2, Color.GREEN)
	t.ok(ring[0].next_pass == null, "the stone copy keeps its one line")
