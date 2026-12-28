# What Energy shows: the charge in the hand, the lane at the lock and no wider
# than the beam, a star that does not stay, the Ultimate's few cuts, its scene
# with stand-ins, and the bar's shake.
extends RefCounted

const Versus := preload("res://modes/versus.gd")
const MatchView := preload("res://view/match_view.gd")
const Kit := preload("res://tests/energy_kit.gd")
const Scene := preload("res://view/energy/ultimate_scene.gd")
const Bars := preload("res://ui/energy_bars.gd")
const Burst := preload("res://view/energy/burst.gd")
const Contacts := preload("res://view/match_contacts.gd")
const Effects := preload("res://view/effects/effects.gd")
const Check := preload("res://tests/check.gd")
const JadeShader := preload("res://view/model/jade_shader.gd")

var _scene: Versus
var _words := Kit.new()


func run(t: Check) -> void:
	_cuts(t)
	_burst(t)
	_shake(t)
	_jade(t)
	var models: bool = MatchView.models
	MatchView.models = false
	_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(_scene)
	_scene.set_physics_process(false)
	_scene.set_process(false)
	await (Engine.get_main_loop() as SceneTree).process_frame
	_beam(t)
	_ultimate(t)
	(Engine.get_main_loop() as SceneTree).root.remove_child(_scene)
	_scene.free()
	MatchView.models = models


func _cuts(t: Check) -> void:
	var rules: Dictionary = Kit.new().k.rules
	var length: int = rules.fighters[0].moves["Eye of the Storm"].scene
	var cuts: Array[int] = [0, Scene.SIDE, Scene.WIDE, length]
	for i: int in cuts.size() - 1:
		t.ok(cuts[i + 1] - cuts[i] >= 60, "each of the camera's views lasts a second (%s)" % [cuts])
	t.ok(Scene.CLICK < length and Scene.CLICK > length * 3 / 4, "the click is shortly before the end")


# Only painted jade lights: cracks a shader hides stay dark, and the paint dims
# with jade_paint. Any other shader is left alone.
func _jade(t: Check) -> void:
	var art: String = "shader_type spatial;\nuniform float glow_on;\nvoid fragment() {\n" \
			+ "\tfloat glow = 1.0;\n\tif (glow > 0.0) { EMISSION = vec3(max(glow, hid)); }\n}\n"
	var made: String = JadeShader.code_of(art)
	t.ok(made.contains("uniform float jade_paint") and made.contains("ALBEDO *= dim")
			and not made.contains("max(glow, hid)"), "the jade shader is patched: " + made)
	t.ok(made.find("ALBEDO *= dim") > made.find("EMISSION = vec3") and made.ends_with("EMISSION *= dim;\n}\n"),
			"the dimming is the last thing its fragment does")
	var plain: String = "shader_type spatial;\nvoid fragment() { ALBEDO = vec3(1.0); }\n"
	t.ok(JadeShader.code_of(plain) == plain, "a shader without jade is left as it is")


# The click's light brightens once and then only fades, so that it is one flash;
# the blow that comes when the scene ends adds no second one.
func _burst(t: Check) -> void:
	for calm: bool in [false, true]:
		var turns: int = 0
		var rising: bool = true
		var last: float = 0.0
		var peak: float = 0.0
		var rules: Dictionary = Kit.new().k.rules
		var left: int = int(rules.fighters[0].moves["Eye of the Storm"].scene) - Scene.CLICK
		for tick: int in left + 1:
			var now: float = Burst.level(float(tick), calm)
			if rising and now < last or not rising and now > last:
				turns += 1
				rising = not rising
			last = now
			peak = maxf(peak, now)
		t.equal(turns, 1, "up once and down once")
		t.ok(last == 0.0, "and out before the scene ends")
		t.ok(peak <= Burst.PEAK[int(calm)], "no brighter than its peak")
	t.ok(Burst.PEAK[1] < Burst.PEAK[0] and Burst.RISE[1] > Burst.RISE[0], "reduced is dimmer and slower")
	var s := Kit.new()
	s.start(18000, 300, 100)
	var event: Dictionary = {"id": 5, "tick": 1, "kind": "hit", "who": 0, "x": 0, "y": 8000, "z": 0,
			"strength": 400, "move": "Eye of the Storm"}
	var drawn: Array = Contacts.read([event], s.k.state, s.k.rules).map(
			func(e: Dictionary) -> String: return e.kind)
	t.ok(drawn.all(func(kind: String) -> bool: return not Effects.KINDS.has(kind)),
			"no second star at the scene's end (%s)" % [drawn])


func _shake(t: Check) -> void:
	var bar := Bars.new()
	bar.build(Vector2(40.0, 40.0), 300.0, Color.BLUE, false)
	bar.show_energy(0)
	bar.refuse()
	bar.show_energy(0)
	t.ok(not is_equal_approx(bar.position.x, 40.0), "a refused press shakes the bar")
	for i: int in Bars.SHAKE.size():
		bar.show_energy(0)
	t.ok(is_equal_approx(bar.position.x, 40.0), "and it comes to rest")
	bar.free()


# A fresh fight with full bars, this many meters apart.
func _start(apart: float) -> void:
	_scene.effects.clear()
	_scene.session.state = Kit.Kit.Match.new_state(_scene.session.rules)
	_scene.session.state.phase = "fight"
	for i: int in 2:
		var fighter: Dictionary = _scene.session.state.fighters[i]
		fighter.x = roundi(apart * 5000.0) * (-1 if i == 0 else 1)
		fighter.energy = 300
	_tick(0)


func _tick(first: int) -> void:
	_scene.step([first, 0])
	_scene.view.draw_between(_scene._older, _scene.session.state, 1.0)
	_scene.effects.frame(1.0 / 60.0, false, _scene.session.state, _scene.session.rules)


func _beam(t: Check) -> void:
	_start(8.0)
	var show: Node3D = _scene.effects.energy_show
	var move: Dictionary = _scene.session.rules.fighters[0].moves["Horizon"]
	var lock: int = int(move.start) - int(_scene.session.rules.combat.beam_lock_ticks)
	_tick(_words.word("Horizon"))
	var sizes: Array[float] = []
	var lanes: Array[bool] = []
	var lane: MeshInstance3D = show._lanes[0]
	var width: float = 0.0
	for i: int in int(move.start) - 2:
		_tick(0)
		sizes.append(show._glows[0].mesh.get_aabb().get_longest_axis_size())
		lanes.append(lane.visible)
		if lane.visible:
			width = lane.mesh.get_aabb().size.z
	t.ok(show._charges[0] and sizes[-1] > sizes[3], "the charge grows in the hand")
	t.equal(lanes.find(true), lock - 2, "the lane shows from the lock and not before")
	t.ok(absf(width - float(int(move.cover) * 2) / 10000.0) < 0.001,
			"and is as wide as what hits (%s)" % width)
	for i: int in 3:
		_tick(0)
	t.ok(not show._charges[0] and show._cores[0].visible, "a star as it leaves")
	for i: int in 8:
		_tick(0)
	t.ok(not show._cores[0].visible and lane.get_parent() == show,
			"gone soon after, a hit's hold or not")


func _ultimate(t: Check) -> void:
	_start(1.8)
	_tick(_words.word("Eye of the Storm"))
	for i: int in 60:
		if int(_scene.session.state.scene_left) > 0:
			break
		_tick(0)
	t.ok(int(_scene.session.state.scene_left) > 0, "the scene starts")
	var camera: Camera3D = _scene.view.get("_camera")
	var places: Array[Vector3] = []
	var lines: Array[bool] = []
	for i: int in 200:
		_tick(0)
		places.append(camera.global_position)
		lines.append((_scene.hud.get("_help") as Label).visible)
	t.ok(places[20].distance_to(places[120]) > 0.5, "stand-ins play it too, from other views")
	t.ok(not lines.has(true), "with nothing written at the bottom")
