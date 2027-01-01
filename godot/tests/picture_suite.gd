# F3's quality and F4's reduced flash, kept across matches and closing the game,
# and never the player's own file outside the game itself.
extends RefCounted

const Sound := preload("res://tests/sound_suite.gd")
const Picture := preload("res://view/picture.gd")
const Front := preload("res://modes/front.gd")
const Versus := preload("res://modes/versus.gd")
const Look := preload("res://view/effects/look.gd")
const Events := preload("res://tests/input_events.gd")
const Check := preload("res://tests/check.gd")

const FOLDER: String = "user://picture_suite"


func run(t: Check) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_clean()
	_file(t)
	_whose(t)
	_matches(t)
	_clean()
	_covered(t)
	_clean()


func _clean() -> void:
	for file_name: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file_name))


func _write(text: String, at: String = Picture.path(FOLDER)) -> void:
	FileAccess.open(at, FileAccess.WRITE).store_string(text)


static func _kept(picture: RefCounted) -> Array:
	return [picture.reduced_flash, picture.quality]


func _file(t: Check) -> void:
	var usual: Array = [false, Look.Quality.HIGH]
	t.equal(_kept(Picture.read(FOLDER)), usual, "the defaults with no file")
	var picture: RefCounted = Picture.read(FOLDER)
	picture.reduced_flash = true
	picture.quality = Look.Quality.LOW
	t.ok(picture.save(), "it saves")
	t.equal(_kept(Picture.read(FOLDER)), [true, Look.Quality.LOW], "and reads back")
	for text: String in ["", "not json", "[1]", "{\"reduced_flash\": true}",
			"{\"version\": 2, \"reduced_flash\": true, \"quality\": 0}",
			"{\"version\": \"1\", \"reduced_flash\": true}",
			"{\"version\": 1, \"reduced_flash\": \"yes\", \"quality\": 7}",
			"{\"version\": 1, \"quality\": 1.5}", "{\"version\": 1, \"quality\": 1e20}",
			" ".repeat(Picture.MAX_BYTES) + "{\"version\": 1, \"reduced_flash\": true}"]:
		_write(text)
		t.equal(_kept(Picture.read(FOLDER)), usual, "unusable: " + text.left(60).strip_edges())
	_clean()
	var later: String = "{\"version\": 2, \"new\": 1}"
	_write(later)
	picture.save()
	t.equal(FileAccess.get_file_as_string(Picture.path(FOLDER) + ".old"), later,
			"a later version's file is kept aside, not written over")
	t.equal(_kept(Picture.read(FOLDER)), [true, Look.Quality.LOW], "and the choice is kept")
	_clean()
	_write("{\"version\": 1, \"reduced_flash\": true}", Picture.path(FOLDER) + ".tmp")
	t.equal(_kept(Picture.read(FOLDER)), [true, Look.Quality.HIGH], "a save cut off still counts")
	t.ok(FileAccess.file_exists(Picture.path(FOLDER))
			and not FileAccess.file_exists(Picture.path(FOLDER) + ".tmp"), "and takes its place")
	# The next save is cut off too: the copy read back is not the one it wrote over.
	_write("{\"vers", Picture.path(FOLDER) + ".tmp")
	t.equal(_kept(Picture.read(FOLDER)), [true, Look.Quality.HIGH], "so a second cut loses nothing")
	_clean()
	var nowhere: RefCounted = Picture.read("")
	t.ok(nowhere.folder == "" and _kept(nowhere) == usual, "without a folder, the defaults")


# Only the screen a player started has the player's file.
func _whose(t: Check) -> void:
	var screen := Node.new()
	Sound._root().add_child(screen)
	var tree: SceneTree = screen.get_tree()
	var was: Node = tree.current_scene
	t.ok(not Picture.is_the_game(screen, "Windows", []), "a screen a script put up is not the game")
	tree.current_scene = screen
	t.ok(Picture.is_the_game(screen, "Windows", []), "the scene the game started is")
	t.ok(not Picture.is_the_game(screen, "headless", []), "not without a picture")
	t.ok(not Picture.is_the_game(screen, "Windows", ["--mode=two"]), "not sent straight into a mode")
	t.ok(Picture.is_the_game(screen, "Windows", ["--mode=bogus"]),
			"a mode there is not leaves the player on the game's own screen")
	tree.current_scene = was
	screen.free()
	var front := Front.new()
	front.save_folder = FOLDER
	Sound._root().add_child(front)
	t.equal(front.picture.folder, "", "a test's first screen keeps nothing")
	Sound._done(front)


func _front() -> Front:
	var front := Front.new()
	front.save_folder = FOLDER
	front.picture = Picture.read(FOLDER)
	Sound._root().add_child(front)
	return front


func _press(front: Front, code: int) -> void:
	front.get_viewport().push_input(Events.key(code, true))


# What a match shows and what it was given.
func _state(game: Versus) -> Array:
	return [game.effects.effects.reduced_flash, game.effects.effects.quality,
			game.effects.effects.hits.glare]


func _matches(t: Check) -> void:
	var front: Front = _front()
	front.start("two")
	var game: Versus = front.running
	t.equal(_state(game), [false, Look.Quality.HIGH, true], "a first match as ever")
	game._process(0.0)
	t.ok("F4: reduced flash (off)" in game.hud._help.text, "the line says off")
	t.ok(not FileAccess.file_exists(Picture.path(FOLDER)), "nothing is written until a key")
	_press(front, KEY_F4)
	_press(front, KEY_F3)
	game._process(0.0)
	t.ok("F4: reduced flash (on)" in game.hud._help.text, "the line says on")
	t.equal(_kept(Picture.read(FOLDER)), [true, Look.Quality.MEDIUM], "F4 and F3 are kept at once")
	front.back()
	var chosen: Array = [true, Look.Quality.MEDIUM, false]
	for mode: String in ["two", "computer", "practice", "lesson"]:
		front.start(mode, "movement" if mode == "lesson" else "normal")
		t.equal(_state(front.running), chosen, "from the start of the next match: " + mode)
		front.running._process(0.0)
		t.ok("F4: reduced flash (on)" in front.running.hud._help.text, "its line says so: " + mode)
		_press(front, KEY_F4)
		t.equal(_kept(Picture.read(FOLDER)), [false, Look.Quality.MEDIUM], "F4 is kept from " + mode)
		_press(front, KEY_F4)
		t.equal(_kept(Picture.read(FOLDER)), [true, Look.Quality.MEDIUM], "and back in " + mode)
		front.back()
	Sound._done(front)
	front = _front()
	front.start("two")
	t.equal(_state(front.running), chosen, "and after the game is closed and opened")
	_press(front, KEY_F4)
	t.equal(_kept(Picture.read(FOLDER)), [false, Look.Quality.MEDIUM], "off is kept too")
	front.back()
	front.start("two")
	t.equal(_state(front.running), [false, Look.Quality.MEDIUM, true], "and stays off")
	Sound._done(front)
	var alone: Versus = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	Sound._root().add_child(alone)
	t.equal(_state(alone), [false, Look.Quality.HIGH, true],
			"a match a tool or a test builds starts from the defaults")
	alone.free()


# The loading cover as it is with a screen: still up, the kept choice not yet on
# the effects. Headless there is none, so it is put back.
func _cover(game: Versus) -> void:
	game.effects.effects.set_reduced_flash(false)
	game.effects.set_quality(Look.Quality.HIGH)
	game.effects.warming = true


func _lift(game: Versus) -> void:
	game.effects.warming = false
	game.call("_uncovered")


# F3 and F4 under the cover change the kept choice, each its own.
func _covered(t: Check) -> void:
	var front: Front = _front()
	front.picture.reduced_flash = true
	front.picture.quality = Look.Quality.MEDIUM
	front.picture.save()
	front.start("two")
	var game: Versus = front.running
	_cover(game)
	_press(front, KEY_F3)
	t.equal(_kept(Picture.read(FOLDER)), [true, Look.Quality.LOW], "F3 under the cover keeps F4's")
	_lift(game)
	t.equal(_state(game), [true, Look.Quality.LOW, false], "and the match has both")
	front.back()
	front.start("computer")
	game = front.running
	_cover(game)
	_press(front, KEY_F4)
	t.equal(_kept(Picture.read(FOLDER)), [false, Look.Quality.LOW], "F4 turns the kept one off")
	_press(front, KEY_F4)
	_press(front, KEY_F3)
	_lift(game)
	t.equal(_state(game), [true, Look.Quality.HIGH, false], "F3 goes round from Low")
	front.back()
	front.start("two")
	t.equal(_state(front.running), [true, Look.Quality.HIGH, false], "a rematch has it")
	front.back()
	front.start("practice")
	_cover(front.running)
	_press(front, KEY_F3)
	front.back()
	front.start("lesson", "movement")
	t.equal(_state(front.running), [true, Look.Quality.MEDIUM, false],
			"left for the menu under the cover, the next mode has it")
	Sound._done(front)
	front = _front()
	front.start("two")
	t.equal(_state(front.running), [true, Look.Quality.MEDIUM, false], "and so does a fresh start")
	Sound._done(front)
