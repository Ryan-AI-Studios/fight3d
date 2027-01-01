# The Picture screen: on the first screen before any match, and from the pause
# menu of each mode, reached only by what a player can press.
extends "res://tests/picture_suite.gd"

const PictureScreen := preload("res://ui/picture_screen.gd")

## More than the longest menu has rows.
const ROWS_AT_MOST: int = 24


func run(t: Check) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_clean()
	_first_screen(t)
	_clean()
	_paused(t)
	_clean()
	_under_the_cover(t)
	_clean()


func _pad(front: Front, button: int) -> void:
	front.get_viewport().push_input(Events.button(button, true))
	front.get_viewport().push_input(Events.button(button, false))


# With a keyboard and with a controller.
func _first_screen(t: Check) -> void:
	var own: bool = FileAccess.file_exists(Picture.path("user://"))
	var front := Front.new()
	front.save_folder = FOLDER
	Sound._root().add_child(front)
	front.choose("picture")
	_press(front, KEY_RIGHT)
	t.equal(front.menu.text_of("flash"), "Reduced flash: On", "a test's screen still changes")
	t.ok(DirAccess.get_files_at(FOLDER).is_empty() and front.picture.folder == ""
			and FileAccess.file_exists(Picture.path("user://")) == own, "and keeps nothing")
	Sound._done(front)
	front = _front()
	front.choose("picture")
	t.equal([front.menu.current(), front.menu.text_of("flash"), front.menu.text_of("effects")],
			["flash", "Reduced flash: Off", "Effects: High"], "the screen, as it starts")
	_press(front, KEY_LEFT)
	t.ok(not FileAccess.file_exists(Picture.path(FOLDER)), "no change, nothing written")
	_press(front, KEY_RIGHT)
	t.equal(_kept(Picture.read(FOLDER)), [true, Look.Quality.HIGH], "right is on, and kept")
	_pad(front, JOY_BUTTON_A)
	t.equal(front.menu.text_of("flash"), "Reduced flash: Off", "A goes round")
	_pad(front, JOY_BUTTON_A)
	_pad(front, JOY_BUTTON_DPAD_DOWN)
	_pad(front, JOY_BUTTON_DPAD_LEFT)
	t.equal(front.menu.text_of("effects"), "Effects: Medium", "left is lower, from a controller")
	_pad(front, JOY_BUTTON_DPAD_LEFT)
	_pad(front, JOY_BUTTON_DPAD_LEFT)
	t.equal(front.menu.text_of("effects"), "Effects: Low", "and stops at Low")
	_pad(front, JOY_BUTTON_A)
	t.equal(_kept(Picture.read(FOLDER)), [true, Look.Quality.MEDIUM], "A goes up, and it is kept")
	_pad(front, JOY_BUTTON_B)
	t.equal(front.menu.current(), "picture", "B goes back")
	front.choose("picture")
	_press(front, KEY_ESCAPE)
	t.equal(front.menu.current(), "picture", "so does Escape")
	front.start("two")
	t.equal(_state(front.running), [true, Look.Quality.MEDIUM, false], "the first blow has it")
	_press(front, KEY_F4)
	front.back()
	front.choose("picture")
	t.equal(front.menu.text_of("flash"), "Reduced flash: Off", "the screen shows what F4 set")
	Sound._done(front)


# The pause menu, down to its Picture row, and in.
func _open(t: Check, front: Front, mode: String, with_pad: bool) -> PictureScreen:
	var game: Versus = front.running
	if with_pad:
		_pad(front, JOY_BUTTON_START)
	else:
		_press(front, KEY_ESCAPE)
	var menu: Node = game.get("menu")
	t.ok(menu != null, "the pause menu opens: " + mode)
	for i: int in ROWS_AT_MOST:
		if menu.list.current() == "picture":
			break
		if with_pad:
			_pad(front, JOY_BUTTON_DPAD_DOWN)
		else:
			_press(front, KEY_DOWN)
	t.equal(menu.list.current(), "picture", "it has the row: " + mode)
	if with_pad:
		_pad(front, JOY_BUTTON_A)
	else:
		_press(front, KEY_ENTER)
	t.ok(game.get("menu") is PictureScreen, "and the row opens the screen: " + mode)
	return game.get("menu") as PictureScreen


# A change acts on the running match, both ways, and F3 and F4 do nothing.
func _paused(t: Check) -> void:
	var front: Front = _front()
	for mode: String in ["two", "computer", "practice", "lesson"]:
		front.start(mode, "movement" if mode == "lesson" else "normal")
		var game: Versus = front.running
		var screen: PictureScreen = _open(t, front, mode, mode in ["computer", "lesson"])
		_press(front, KEY_RIGHT)
		t.equal(_state(game), [true, Look.Quality.HIGH, false], "on at once: " + mode)
		_press(front, KEY_DOWN)
		_press(front, KEY_LEFT)
		t.equal(_state(game), [true, Look.Quality.MEDIUM, false], "quality at once: " + mode)
		t.equal(_kept(Picture.read(FOLDER)), [true, Look.Quality.MEDIUM], "and kept: " + mode)
		_press(front, KEY_F4)
		_press(front, KEY_F3)
		t.equal([_state(game), _kept(Picture.read(FOLDER)), screen.list.text_of("flash"),
				screen.list.text_of("effects")], [[true, Look.Quality.MEDIUM, false],
				[true, Look.Quality.MEDIUM], "Reduced flash: On", "Effects: Medium"],
				"F3 and F4 do nothing while it is open: " + mode)
		_press(front, KEY_RIGHT)
		_press(front, KEY_UP)
		_pad(front, JOY_BUTTON_A)
		t.equal(_state(game), [false, Look.Quality.HIGH, true], "and off again: " + mode)
		t.equal(_kept(Picture.read(FOLDER)), [false, Look.Quality.HIGH], "off is kept: " + mode)
		_pad(front, JOY_BUTTON_B)
		t.ok(game.get("menu") == null, "B goes back to the fight: " + mode)
		_press(front, KEY_F4)
		t.equal(_kept(Picture.read(FOLDER)), [true, Look.Quality.HIGH], "where F4 acts: " + mode)
		_press(front, KEY_F4)
		front.back()
	Sound._done(front)


# Opened under the loading cover, a change is kept and goes on as it lifts.
func _under_the_cover(t: Check) -> void:
	var front: Front = _front()
	front.start("two")
	var game: Versus = front.running
	_cover(game)
	_open(t, front, "under the cover", false)
	_press(front, KEY_RIGHT)
	t.equal(_kept(Picture.read(FOLDER)), [true, Look.Quality.HIGH], "kept under the cover")
	t.equal(_state(game), [false, Look.Quality.HIGH, true], "not yet put on the effects")
	_lift(game)
	t.equal(_state(game), [true, Look.Quality.HIGH, false], "and on as it lifts")
	Sound._done(front)
