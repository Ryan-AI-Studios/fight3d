# Plays moves in the versus scene at a fixed step and saves pictures at set
# times after the contact, with one sheet of them. Not a suite. Run Godot in a
# window with --resolution 1920x1080 and pass: -- <folder> [name,name] [quality]
# [overdraw] shows how many see-through layers lie over each other.
extends SceneTree

const InputWord := preload("res://sim/input_word.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const K: int = InputWord.KICK
const G: int = InputWord.GUARD
const R: int = InputWord.RIGHT
const L: int = InputWord.LEFT
const U: int = InputWord.UP
const D: int = InputWord.DOWN

## Ticks after the moment: 0.03, 0.1, 0.2, 0.35, 0.6 and 1.0 seconds.
const AFTER: Array[int] = [2, 6, 12, 21, 36, 60]
const FlashMatch := preload("res://tests/flash_match.gd")
const FlashCount := preload("res://tests/flash_count.gd")
## Name: meters apart, player 1's and 2's first words, the event that starts the
## clock and, for player 2, what is held afterwards.
const SCENES: Dictionary = {
	"light": [1.6, D | K, 0, "hit", 0],
	"hit": [1.7, H, 0, "hit", 0],
	"heavy": [1.8, L | H, 0, "hit", 0],
	"block": [1.7, H, G, "block", G],
	"counter": [1.7, H, D | V, "counter", 0],
	"heavy-counter": [1.8, L | H, D | V, "counter", 0],
	"launch": [1.6, L | V, 0, "launch", 0],
	"knockdown": [1.7, D | V, 0, "knockdown", 0],
	"sweep": [1.8, D | H, 0, "swing", 0],
	"kick": [1.5, K, 0, "swing", 0],
	"landing": [3.0, InputWord.JUMP, 0, "land", 0],
	"dash": [3.0, U, 0, "dash", 0],
	# Opposite walls, where the camera is farthest.
	"far": [17.2, H, 0, "swing", 0],
}

var _scene: Node
var _folder: String
var _failures: int = 0
var _state: Dictionary


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Usage: ... -- <folder> [names] [quality]")
		quit(1)
		return
	_folder = args[0]
	_run(args)


func _run(args: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(_folder)
	if args.has("overdraw"):
		root.debug_draw = Viewport.DEBUG_DRAW_OVERDRAW
	root.borderless = true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	await process_frame
	var rest: Array = Array(args.slice(1)).filter(func(a: String) -> bool: return a != "overdraw")
	var names: Array = Array(String(rest[0]).split(",")) if rest.size() > 0 else SCENES.keys()
	var quality: String = rest[1] if rest.size() > 1 else "2"
	if not names.all(func(a: String) -> bool: return SCENES.has(a)) or quality not in ["0", "1", "2"]:
		printerr("Usage: ... -- <folder> [scene names] [quality 0, 1 or 2] [overdraw]")
		quit(1)
		return
	for name: String in names:
		await _play(name, SCENES[name], int(quality))
	print("Shot failures: %d" % _failures)
	quit(1 if _failures > 0 else 0)


func _play(name: String, scene: Array, quality: int) -> void:
	if _scene != null:
		_scene.queue_free()
		await process_frame
	_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	# Past the opening, so that presses count.
	_scene.session.state.phase = "fight"
	_scene.set_physics_process(false)
	while _scene.effects.warming:
		await process_frame
	_scene.set_process(false)
	_scene.effects.set_quality(quality)
	var half: int = roundi(float(scene[0]) * 5000.0)
	_scene.session.state.fighters[0].x = -half
	_scene.session.state.fighters[1].x = half
	var pictures: Array[Image] = []
	var since: int = -1
	var words: Array = [scene[1], scene[2]]
	for tick: int in 200:
		var events: Array = await _tick(words)
		words = [scene[1] if name == "landing" and tick < 2 else 0, scene[4]]
		if since < 0:
			if events.has(scene[3]):
				since = 0
				pictures.append(await _save("%s-00" % name))
		else:
			since += 1
			if AFTER.has(since):
				pictures.append(await _save("%s-%02d" % [name, since]))
			if since >= AFTER[-1]:
				break
	if since < 0:
		printerr("%s: no %s happened" % [name, scene[3]])
		_failures += 1
		return
	_sheet(name, pictures)


## One tick and one drawn frame. Returns the kinds of the tick's events.
func _tick(words: Array) -> Array:
	var before: int = _scene.session.confirmed_inputs.size()
	_scene.step(words)
	var kinds: Array = _scene.effects.last_kinds.duplicate()
	_draw(1.0 / 60.0)
	await process_frame
	return kinds if _scene.session.confirmed_inputs.size() > before else []


func _draw(delta: float) -> void:
	_scene.view.draw_between(_scene._older, _scene.session.state, 1.0)
	_scene.effects.frame(delta, false, _scene.session.state, _scene.session.rules)
	_scene.hud.set_lines("", "", "")


func _save(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null or image.save_png(_folder.path_join(name + ".png")) != OK:
		printerr("Could not save " + name)
		_failures += 1
		return Image.create(16, 9, false, Image.FORMAT_RGB8)
	print("%s: effects change %.1f%% of the picture" % [name, await _share(image) * 100.0])
	return image


# Measured as the flash count does it, against the same frame without effects.
func _share(with: Image) -> float:
	_scene.effects.effects.visible = false
	_scene.effects.effects.screen.visible = false
	await process_frame
	await RenderingServer.frame_post_draw
	var without: Image = root.get_texture().get_image()
	_scene.effects.effects.visible = true
	_scene.effects.effects.screen.visible = true
	return FlashMatch.share(FlashCount.luminances(with), FlashCount.luminances(without))


func _sheet(name: String, pictures: Array[Image]) -> void:
	var cell := Vector2i(640, 360)
	var sheet: Image = Image.create(cell.x * 4, cell.y * 2, false, Image.FORMAT_RGB8)
	for i: int in pictures.size():
		var small: Image = pictures[i].duplicate()
		small.convert(Image.FORMAT_RGB8)
		small.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(small, Rect2i(Vector2i.ZERO, cell), Vector2i(i % 4, i / 4) * cell)
	sheet.save_png(_folder.path_join("sheet-%s.png" % name))
	print("sheet %s" % name)
