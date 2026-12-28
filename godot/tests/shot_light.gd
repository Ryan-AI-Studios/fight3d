# The arena's light, pictured at the same moments every time, so that before and
# after can be laid side by side. Needs a window:
# godot --path godot --script res://tests/shot_light.gd -- --out=folder
#     [--mask] [--no-sun] [--no-art] [--no-glow] [--quality=0] [--only=match]
# --mask paints the fighters flat, to measure them against what is round them.
extends SceneTree

const Kit := preload("res://tests/sim_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Units := preload("res://view/units.gd")
const InputWord := preload("res://sim/input_word.gd")

## Ticks after the press at which the sword arc and the beam are pictured.
const ARC_TICKS: Array[int] = [13, 15, 17, 19]
const ULTIMATE_TICKS: Array[int] = [30, 90, 150, 210]
const OFFER_TICKS: Array[int] = [80, 200, 290, 380]
const BEAM_TICKS: Array[int] = [36, 40, 44]
## Which surfaces the mask paints: a fighter's fur or robe, and the rest of him.
const MASKED: Array = [["Cloth", Color(1, 0, 1), Color(1, 0, 0)], ["Fur", Color(0, 1, 0), Color(0, 1, 1)]]

var _out: String = "."
var _models: bool = true
var _glow: bool = true
var _only: String = ""
var _mask: bool = false
var _sun: bool = true
var _quality: int = 2


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--only="):
			_only = arg.get_slice("=", 1)
		elif arg == "--mask":
			_mask = true
		elif arg == "--no-sun":
			_sun = false
		elif arg == "--no-art":
			_models = false
		elif arg == "--no-glow":
			_glow = false
		elif arg.begins_with("--quality="):
			_quality = int(arg.get_slice("=", 1))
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
	await _effect("arc", InputWord.HORIZONTAL, ARC_TICKS)
	await _effect("beam", InputWord.RIGHT | InputWord.ENERGY, BEAM_TICKS)
	await _effect("ultimate", InputWord.ULTIMATE, ULTIMATE_TICKS, 1.8)
	# A last clean blow at match point, to see the offer of the Final Stroke, and
	# the stroke itself.
	await _effect("offer", InputWord.HORIZONTAL, OFFER_TICKS, 1.4, true)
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
	scene.arena.set_quality(_quality)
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
	if not _sun:
		scene.arena.sun.visible = false
	if _mask:
		scene.arena.environment.glow_enabled = false
		for i: int in 2:
			_paint(scene.model(i))
	for i: int in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("saved ", name)
	scene.queue_free()
	await process_frame


# A real match played tick by tick at a fixed step, so that every look pictures
# the same moment of an effect.
func _effect(name: String, word: int, ticks: Array[int], apart: float = 3.2,
		match_point: bool = false) -> void:
	if _mask or (_only != "" and not name.begins_with(_only)):
		return
	var game: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	root.add_child(game)
	game.session.state.phase = "fight"
	game.session.rules.combat.endless = 1
	game.set_physics_process(false)
	while game.effects.warming:
		await process_frame
	game.set_process(false)
	game.effects.set_quality(_quality)
	game.view.arena.environment.glow_enabled = _glow
	game.view.arena.sun.visible = _sun
	for child: Node in game.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = false
	game.session.state.fighters[0].x = int(Units.METER * apart * -0.5)
	game.session.state.fighters[1].x = int(Units.METER * apart * 0.5)
	if match_point:
		game.session.rules.combat.endless = 0
		game.session.state.wins[0] = int(game.session.rules.combat.rounds_to_win) - 1
		game.session.state.fighters[1].health = 1
	game.session.state.fighters[0].energy = 300
	var older: Dictionary = game.session.state.duplicate(true)
	# Stood a while first, so that hair and cloth have settled.
	for tick: int in range(-30, int(ticks.back()) + 1):
		var pressed: int = word if tick == 1 else 0
		if match_point and tick in [90, 91]:
			pressed = InputWord.DOWN
		elif match_point and tick in [93, 94, 95]:
			pressed = InputWord.RIGHT | InputWord.ENERGY
		game.step([pressed, 0])
		var state: Dictionary = game.session.state
		game.view.draw_between(older, state, 1.0)
		for i: int in 2:
			if game.view.model(i) != null:
				game.view.model(i).set_process(false)
				game.view.model(i).settle(1.0 / 60.0)
		game.effects.frame(1.0 / 60.0, false, state, game.session.rules)
		older = state.duplicate(true)
		if ticks.has(tick):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s-%02d.png" % [_out, name, tick])
			print("saved ", name, " ", tick)
	game.queue_free()
	await process_frame


func _paint(model: Node) -> void:
	if model == null:
		return
	var marks: Array = MASKED[0] if model.staff == null else MASKED[1]
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var own: Material = mesh.mesh.surface_get_material(surface)
			var flat := StandardMaterial3D.new()
			flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flat.disable_fog = true
			flat.cull_mode = BaseMaterial3D.CULL_DISABLED
			flat.albedo_color = marks[1] if own != null and own.resource_name == marks[0] else marks[2]
			# The sword and the staff, to see that they read against what is behind.
			if mesh == model.staff or mesh == model.weapon:
				flat.albedo_color = Color(1, 1, 0)
			# The stand-in head, which is not his, is left out of every number.
			if own != null and own.resource_name == "TempHead":
				flat.albedo_color = Color(0, 0, 1)
			mesh.material_override = null
			mesh.set_surface_override_material(surface, flat)
