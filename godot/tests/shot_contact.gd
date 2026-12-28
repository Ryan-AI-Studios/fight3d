# Strips of moves around the tick they land on, by the match camera: one row a
# move, at 3 and 1 ticks before the hit, on it, and 4 and 10 after. Not a suite.
# Run in a window with --resolution 1920x1080: -- <sheet.png> [move,move]
extends SceneTree

const Attacks := preload("res://sim/attacks.gd")
const InputWord := preload("res://sim/input_word.gd")
const Loader := preload("res://data/loader.gd")

const SHOWN: Array[int] = [-3, -1, 0, 4, 10]
const WORST: String = "Storm Lunge,Turning Tide,Long Thrust,Heaven Splitter,Air Drop,Crosswind,Root Splitter"
## The part of the picture the fighters are in, and how small a cell is.
const CUT := Rect2i(360, 180, 1200, 750)
const CELL := Vector2i(480, 300)

var _scene: Node
var _failures: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Usage: ... -- <sheet.png> [moves]")
		quit(1)
		return
	var names: PackedStringArray = (args[1] if args.size() > 1 else WORST).split(",")
	var known: Array = []
	for fighter: Dictionary in Loader.load_rules().rules.fighters:
		known.append_array((fighter.moves as Dictionary).keys())
	for name: String in names:
		if not known.has(name):
			printerr("Unknown move: \"%s\"" % name)
			quit(1)
			return
	_run(args[0], names)


func _run(path: String, names: PackedStringArray) -> void:
	root.borderless = true
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	await process_frame
	var sheet: Image = Image.create(CELL.x * SHOWN.size(), CELL.y * names.size(), false,
			Image.FORMAT_RGB8)
	for row: int in names.size():
		var pictures: Array[Image] = await _play(names[row])
		for i: int in pictures.size():
			sheet.blit_rect(pictures[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i, row) * CELL)
	if sheet.save_png(path) != OK:
		_failures += 1
	print("Shot failures: %d" % _failures)
	quit(1 if _failures > 0 else 0)


func _play(name: String) -> Array[Image]:
	if _scene != null:
		_scene.queue_free()
		await process_frame
	_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	# Straight into a fight that never ends, so that no round gets in the way.
	_scene.session.state.phase = "fight"
	_scene.session.rules.combat.endless = 1
	_scene.set_physics_process(false)
	while _scene.effects.warming:
		await process_frame
	_scene.set_process(false)
	var fighters: Array = _scene.session.state.fighters
	var move: Dictionary = _scene.session.rules.fighters[fighters[0].who].moves[name]
	# Most of the way out, with room for the ground the move itself covers.
	var apart: int = int(move.reach) * 4 / 5 + int(move.travel) * 3 / 4
	fighters[0].x = -apart / 2
	fighters[1].x = apart / 2
	if move.direction == "air":
		await _tick([InputWord.JUMP, 0])
		for i: int in 9:
			await _tick([0, 0])
	Attacks.begin(_scene.session.state.fighters[0], _scene.session.state.fighters[1], name,
			move.direction != "air")
	var frames: Array[Image] = []
	var landed: int = -1
	for tick: int in 90:
		var kinds: Array = await _tick([0, 0])
		await RenderingServer.frame_post_draw
		var picture: Image = root.get_texture().get_image().get_region(CUT)
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		frames.append(picture)
		if landed < 0 and kinds.has("hit"):
			landed = frames.size() - 1
		if landed >= 0 and frames.size() > landed + SHOWN[-1]:
			break
	var chosen: Array[Image] = []
	if landed < 0:
		printerr(name + ": it did not land")
		_failures += 1
		return chosen
	for offset: int in SHOWN:
		chosen.append(frames[clampi(landed + offset, 0, frames.size() - 1)])
	return chosen


func _tick(words: Array) -> Array:
	_scene.step(words)
	var kinds: Array = _scene.effects.last_kinds.duplicate()
	_scene.view.draw_between(_scene._older, _scene.session.state, 1.0)
	_scene.effects.frame(1.0 / 60.0, false, _scene.session.state, _scene.session.rules)
	_scene.hud.set_lines("", "", "")
	await process_frame
	return kinds
