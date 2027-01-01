# Energy shapes have soft edges and no border: a stroke and the beam's lane thin
# to nothing at their sides, the lane stays inside the width that hits, and no
# beam, ball or flash draws a dark line round itself.
extends RefCounted

const Flat := preload("res://view/energy/flat.gd")
const UltimateShow := preload("res://view/energy/ultimate_show.gd")
const Team := preload("res://view/model/team.gd")
const ModelFighter := preload("res://view/model/model_fighter.gd")
const MatchView := preload("res://view/match_view.gd")
const Art := preload("res://view/model/art.gd")
const Strike := preload("res://tests/strike_kit.gd")
const TickClock := preload("res://tests/tick_clock.gd")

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
	_torn(t)
	_stroke(t)
	_priorities(t)
	# The finder finds a dark color however it is spelled, and only a dark one.
	t.equal(_dark("vec3(0.05, 0.02, 0.09) vec3( 0.0,0.0,0.0 ) vec3(0.05, 0.5, 0.0)"), 2, "dark colors")
	for name: String in SHADERS:
		var code: String = (load("res://view/effects/shaders/%s.gdshader" % name) as Shader).code
		t.ok(_dark(code) == 0, "%s draws no dark line" % name)
	_glow(t)
	_in_a_scene(t)


# The view itself asks for the quieter glow while an Ultimate's scene is held.
func _in_a_scene(t: RefCounted) -> void:
	if Art.manifest("shihou").is_empty():
		t.skip("art", "no art here, so no fighter to draw in a scene")
		return
	var before: bool = MatchView.models
	MatchView.models = true
	var strike := Strike.new(["shihou", "itsuki"])
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	var state: Dictionary = strike.k.state.duplicate(true)
	state.scene_left = 200
	state.scene_by = [1, 0]
	view.draw_between(state, state, 1.0)
	var glow := (view.model(0)._outlines[0][1] as ShaderMaterial).next_pass as ShaderMaterial
	t.equal(glow.get_shader_parameter("show"), ModelFighter.SCENE_GLOW,
			"the view quietens the glow in an Ultimate's scene")
	view.free()
	MatchView.models = before


# How many colors written out as three numbers have all three under 0.1.
func _dark(code: String) -> int:
	var plain := RegEx.create_from_string("vec3\\(\\s*([0-9.]+)\\s*,\\s*([0-9.]+)\\s*,\\s*([0-9.]+)\\s*\\)")
	return plain.search_all(code).filter(func(found: RegExMatch) -> bool:
		return range(1, 4).all(func(i: int) -> bool: return found.get_string(i).to_float() < 0.1)).size()


# No two triangles of a stroke lie over each other: together they cover its
# outline once and no more.
func _stroke(t: RefCounted) -> void:
	var shape := Flat.new()
	shape.stroke(Vector3.LEFT, Vector3.RIGHT, 0.4, Vector3.BACK)
	var covered: float = 0.0
	for i: int in range(0, shape._points.size(), 3):
		var a: Vector3 = shape._points[i]
		covered += (shape._points[i + 1] - a).cross(shape._points[i + 2] - a).length() * 0.5
	# Two long, its outer corners 0.32 to each side.
	t.ok(absf(covered - 0.64) < 0.001, "a stroke is drawn once over, not %s of 0.64" % covered)
	shape.free()


# The white of every cut lies over every cut's color.
func _priorities(t: RefCounted) -> void:
	var show := UltimateShow.new()
	var glows: Array = show._glows.map(func(cut: Flat) -> int: return cut.material_override.render_priority)
	var cores: Array = show._cores.map(func(cut: Flat) -> int: return cut.material_override.render_priority)
	t.equal([glows, cores], [[4, 4, 4, 4, 4, 4, 4], [5, 5, 5, 5, 5, 5, 5]], "the cuts' priorities")
	show.free()


# A cut of an Ultimate is light, not a shape: no point of it ends whole or sharp.
func _torn(t: RefCounted) -> void:
	var sharp: int = 0
	var uneven: int = 0
	for number: int in 7:
		var shape := Flat.new()
		shape.torn(Vector3.ZERO, Vector3.RIGHT, 1.0, 0.2, Vector3.BACK, number)
		var reach: Array[float] = [0.0, 0.0]
		var across: float = 0.0
		for point: Vector3 in shape._points:
			var end: int = int(point.x < 0.0)
			reach[end] = maxf(reach[end], absf(point.x))
			across = maxf(across, absf(point.y))
		for i: int in shape._points.size():
			var point: Vector3 = shape._points[i]
			if shape._amounts[i] > 0.0 and (absf(point.x) > reach[int(point.x < 0.0)] - 0.001
					or absf(point.y) > across - 0.001):
				sharp += 1
		uneven += int(absf(reach[0] - reach[1]) > 0.02)
		shape.free()
	t.equal(sharp, 0, "a torn cut is gone at its ends and sides")
	t.ok(uneven >= 4, "most cuts' two ends are not the same length")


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
