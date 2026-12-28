# What Energy shows: the charge on the blade, the lane at the lock and no wider
# than the beam, a star that does not stay, the Ultimate's few cuts, its scene
# with stand-ins, and the bar's shake.
extends RefCounted

const Versus := preload("res://modes/versus.gd")
const MatchView := preload("res://view/match_view.gd")
const Kit := preload("res://tests/energy_kit.gd")
const Scene := preload("res://view/energy/ultimate_scene.gd")
const Bars := preload("res://ui/energy_bars.gd")
const Check := preload("res://tests/check.gd")

var _scene: Versus
var _words := Kit.new()


func run(t: Check) -> void:
	_cuts(t)
	_shake(t)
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
	t.ok(show._charges[0] and sizes[-1] > sizes[3], "the charge grows along the blade")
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
