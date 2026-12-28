# Labelled strips of Shihou's Energy moves and Ultimate in a match, against
# Itsuki, from the match's own camera. Not a suite. Needs a window.
# Run: Godot --path godot --resolution 960x540 --script res://tests/shot_shihou_energy.gd --
#      <folder> [reduced]
extends SceneTree

const InputWord := preload("res://sim/input_word.gd")
const Match := preload("res://sim/match.gd")

const CELL := Vector2i(480, 270)
const COLUMNS: int = 4
## Each sheet: the press, how far apart, and the steps to picture, each with its
## label. A scene's tick is its step less the strike's start.
const SHEETS: Array = [
	["pebble", InputWord.ENERGY, 4.0, [[8, "gathering"], [17, "drawn back"], [20, "flinging"],
			[23, "it leaves the free hand"], [27, "flying"], [32, "flying"], [38, "arrives"],
			[50, "recovering"]]],
	["pillar", InputWord.RIGHT | InputWord.ENERGY, 6.0, [[10, "drawn back"], [24, "aim locks"],
			[31, "about to"], [35, "it hits, tick 34"], [40, "live"], [46, "thinning"],
			[52, "drawing back"], [70, "recovering"]]],
	["ultimate_strike", InputWord.ULTIMATE, 1.8, [[5, "gathering"], [12, "leaping"], [17, "coming down"],
			[20, "it lands, tick 20"]]],
	["ultimate_scene", InputWord.ULTIMATE, 1.8, [[25, "scene 5"], [55, "plants the staff"],
			[90, "it grows"], [120, "swelling"], [155, "the peak"], [190, "over him"],
			[225, "hangs"], [248, "drops"], [258, "ink"], [264, "lands"], [282, "clearing"],
			[296, "leans on it"], [318, "yawns"], [330, "yawns"], [345, "settles"],
			[362, "back to the fight"]]],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Usage: ... -- <folder> [reduced]")
		quit(1)
		return
	create_timer(300.0).timeout.connect(func() -> void:
		print("timed out")
		quit(1))
	var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	scene.fighters.assign(["shihou", "itsuki"])
	root.add_child(scene)
	scene.session.rules.combat.endless = 1
	scene.set_physics_process(false)
	while scene.effects.warming:
		await process_frame
	scene.set_process(false)
	var reduced: bool = args.has("reduced")
	if reduced:
		scene.effects.effects.set_reduced_flash(true)
	var label := Label.new()
	label.position = Vector2(12.0, 150.0)
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	var layer := CanvasLayer.new()
	layer.layer = 50
	layer.add_child(label)
	root.add_child(layer)
	for sheet: Array in SHEETS:
		scene.effects.clear()
		scene.session.state = Match.new_state(scene.session.rules)
		scene.session.state.phase = "fight"
		scene._older = scene.session.state.duplicate(true)
		for i: int in 2:
			var fighter: Dictionary = scene.session.state.fighters[i]
			fighter.x = roundi(float(sheet[2]) * 5000.0) * (-1 if i == 0 else 1)
			fighter.energy = 300
		for i: int in 20:
			await _frame(scene, 0)
		var shots: Array = sheet[3]
		var page := Image.create_empty(CELL.x * COLUMNS,
				CELL.y * ceili(shots.size() / float(COLUMNS)), false, Image.FORMAT_RGBA8)
		var step: int = 0
		for n: int in shots.size():
			while step < int(shots[n][0]):
				await _frame(scene, int(sheet[1]) if step == 0 else 0)
				step += 1
			label.text = "%s: %s" % [sheet[0], shots[n][1]]
			await process_frame
			await RenderingServer.frame_post_draw
			var shot: Image = root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			shot.resize(CELL.x, CELL.y)
			page.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL),
					Vector2i((n % COLUMNS) * CELL.x, (n / COLUMNS) * CELL.y))
		var path: String = "%s/%s%s.png" % [args[0], sheet[0], "_reduced" if reduced else ""]
		page.save_png(path)
		print("saved ", path)
	quit()


func _frame(scene: Node, word: int) -> void:
	scene.step([word, 0])
	scene.view.draw_between(scene._older, scene.session.state, 1.0)
	scene.effects.frame(1.0 / 60.0, false, scene.session.state, scene.session.rules)
	await process_frame
