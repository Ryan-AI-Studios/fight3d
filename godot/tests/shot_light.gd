# The arena's light, pictured at the same moments every time, so that before and
# after can be laid side by side. Needs a window:
# godot --path godot --script res://tests/shot_light.gd -- --out=folder
#     [--no-art] [--no-glow] [--only=match]
extends SceneTree

const Kit := preload("res://tests/sim_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Units := preload("res://view/units.gd")

var _out: String = "."
var _models: bool = true
var _glow: bool = true
var _only: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--only="):
			_only = arg.get_slice("=", 1)
		elif arg == "--no-art":
			_models = false
		elif arg == "--no-glow":
			_glow = false
	root.size = Vector2i(1920, 1080)
	var pair: Array[String] = ["itsuki", "shihou"]
	await _shot("match", pair, 3.2)
	for quarter: int in [1, 2, 3]:
		await _shot("side%d" % quarter, pair, 3.2, quarter * 0.25)
	await _shot("close", pair, 1.4)
	await _shot("mirror-shihou", ["shihou", "shihou"], 3.2)
	await _shot("mirror-itsuki", ["itsuki", "itsuki"], 3.2)
	await _shot("lying", pair, 3.2, 0.0, "lie")
	for who: int in 2:
		for turn: int in 2:
			await _shot("near-%s-%d" % [pair[who], turn], pair, 3.2, turn * 0.5, "idle", who)
	quit()


# apart is in meters and view in turns. near, when given, is the fighter the
# camera steps up to in place of the fight camera.
func _shot(name: String, pair: Array[String], apart: float, view: float = 0.0,
		action: String = "idle", near: int = -1) -> void:
	if _only != "" and not name.begins_with(_only):
		return
	var kit := Kit.new(pair)
	var scene := MatchView.new()
	scene.models = _models
	root.add_child(scene)
	scene.build(kit.rules)
	scene.arena.environment.glow_enabled = _glow
	var older: Dictionary = kit.state.duplicate(true)
	for tick: int in range(1, 61):
		var state: Dictionary = kit.state.duplicate(true)
		state.tick += tick
		state.view = int(view * Units.TURN)
		for i: int in 2:
			state.fighters[i].x = int(apart * Units.METER * (i - 0.5))
			state.fighters[i].z = 0
			state.fighters[i].facing = 0 if i == 0 else int(Units.TURN) >> 1
			state.fighters[i].action = action if i == 1 else "idle"
			state.fighters[i].action_tick = tick
		scene.observe(state)
		scene.draw_between(older, state, 1.0)
		for i: int in 2:
			if scene.model(i) != null:
				scene.model(i).set_process(false)
				scene.model(i).settle(1.0 / 60.0)
		older = state
	if near >= 0:
		var camera: Camera3D = root.get_camera_3d()
		var at: Vector3 = scene.body(near).position + Vector3.UP * 0.9
		# Before him, a little to the side, and again from behind.
		var front := Vector3(1.0 if near == 0 else -1.0, 0.0, 0.0)
		var from: Vector3 = Basis(Vector3.UP, view * TAU) * (front * 1.9 + Vector3(0.0, 0.25, 1.6))
		camera.fov = 40.0
		camera.look_at_from_position(at + from, at)
		scene.arena.face(camera.transform)
	for i: int in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("saved ", name)
	scene.queue_free()
	await process_frame
