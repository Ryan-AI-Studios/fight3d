# Plays the versus scene with scripted inputs in a window and saves pictures.
# Not a suite. Run Godot windowed and pass: -- <folder for the pictures>
extends SceneTree

const InputWord := preload("res://sim/input_word.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const K: int = InputWord.KICK
const G: int = InputWord.GUARD
const R: int = InputWord.RIGHT
const L: int = InputWord.LEFT
const D: int = InputWord.DOWN

var _scene: Node
var _folder: String


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Usage: ... -- <folder for the pictures>")
		quit(1)
		return
	_folder = args[0]
	_run()


# Starts over with the fighters a chosen distance apart, in meters.
func _reset(apart: float) -> void:
	if _scene != null:
		_scene.queue_free()
		await process_frame
	_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_scene.set_physics_process(false)
	var half: int = roundi(apart * 5000.0)
	_scene.session.state.fighters[0].x = -half
	_scene.session.state.fighters[1].x = half


func _play(first: int, second: int = 0, ticks: int = 1) -> void:
	for i: int in ticks:
		_scene.step([first, second])


func _save(name: String) -> void:
	_scene._older = _scene.session.state.duplicate(true)
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png(_folder.path_join(name + ".png"))
	print("saved %s %dx%d" % [name, image.get_width(), image.get_height()])


func _run() -> void:
	# The tree is not ready to add to during _initialize.
	await process_frame
	# Wind-ups: a high horizontal against a low horizontal, then two verticals.
	await _reset(2.4)
	_play(H, D | H)
	_play(0, 0, 8)
	await _save("1-windup-high-and-low")
	await _reset(2.4)
	_play(V, D | V)
	_play(0, 0, 10)
	await _save("2-windup-vertical-mid-and-low")
	await _reset(2.0)
	_play(L | H, L | K)
	_play(0, 0, 10)
	await _save("3-windup-mid-horizontal-and-kick")
	await _reset(1.7)
	_play(H)
	_play(0, 0, 13)
	await _save("4-hit")
	await _reset(1.7)
	_play(V, G)
	_play(0, G, 17)
	await _save("5-block")
	await _reset(1.7)
	_play(L | V)
	_play(0, 0, 40)
	await _save("6-launch")
	await _reset(1.7)
	_play(D | V)
	_play(0, 0, 70)
	await _save("7-knockdown")
	await _reset(1.8)
	_scene.view.debug.visible = true
	_play(H)
	_play(0, 0, 13)
	await _save("8-debug-shapes")
	_play(0, 0, 40)
	await _save("9-debug-advantage")
	quit()
