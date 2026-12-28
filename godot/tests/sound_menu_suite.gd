# The volume settings, the screen that changes them, and the cues a match asks
# for by itself.
extends RefCounted

const Sound := preload("res://tests/sound_suite.gd")
const Volume := preload("res://view/sound/volume.gd")
const Front := preload("res://modes/front.gd")
const Events := preload("res://tests/input_events.gd")
const Check := preload("res://tests/check.gd")

const FOLDER: String = "user://sound_suite"


func run(t: Check) -> void:
	_volume_file(t)
	_menu(t)
	_modes(t)


func _volume_file(t: Check) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.remove_absolute(Volume.path(FOLDER))
	var full: Dictionary = {"master": 10, "effects": 10}
	t.equal(Volume.read(FOLDER), full, "full volume at first")
	t.ok(Volume.save(FOLDER, {"master": 3, "effects": 0}), "it saves")
	t.equal(Volume.read(FOLDER), {"master": 3, "effects": 0}, "and reads back")
	Volume.apply(Volume.read(FOLDER))
	t.ok(AudioServer.is_bus_mute(Volume.bus()) and not AudioServer.is_bus_mute(0),
			"nought is silent")
	t.ok(AudioServer.get_bus_volume_db(0) < -15.0, "three tenths is quiet")
	for text: String in ["not json", "[1]", "{\"master\": \"loud\"}"]:
		FileAccess.open(Volume.path(FOLDER), FileAccess.WRITE).store_string(text)
		t.equal(Volume.read(FOLDER), full, "unusable: " + text)
	DirAccess.remove_absolute(Volume.path(FOLDER))
	Volume.apply(full)


func _menu(t: Check) -> void:
	var front := Front.new()
	front.save_folder = FOLDER
	Sound._root().add_child(front)
	front.sample.streams["hit_light"] = [Sound._stream()]
	front.choose("sound")
	t.equal(front.menu.current(), "master", "the sound screen")
	front._unhandled_input(_key(KEY_LEFT))
	t.equal(front.volume.master, 9, "left is quieter, from the keyboard")
	t.ok(not front.sample.playing().is_empty(), "and is heard")
	front._unhandled_input(Events.button(JOY_BUTTON_DPAD_DOWN, true))
	front._unhandled_input(Events.button(JOY_BUTTON_DPAD_LEFT, true))
	front._unhandled_input(Events.button(JOY_BUTTON_DPAD_LEFT, true))
	front._unhandled_input(Events.button(JOY_BUTTON_DPAD_RIGHT, true))
	t.equal(front.volume.effects, 9, "and from a controller")
	t.equal(front.menu.text_of("effects"), "Effects: 90%", "shown")
	t.equal(Volume.read(FOLDER), {"master": 9, "effects": 9}, "and saved")
	front._unhandled_input(Events.button(JOY_BUTTON_A, true))
	front._unhandled_input(Events.button(JOY_BUTTON_A, true))
	t.equal(front.volume.effects, 0, "choosing goes round past full")
	front._unhandled_input(_key(KEY_ESCAPE))
	t.equal(front.menu.current(), "sound", "Escape goes back")
	front.choose("sound")
	front.choose("back")
	t.equal(front.menu.current(), "sound", "so does Back")
	Sound._done(front)
	DirAccess.remove_absolute(Volume.path(FOLDER))
	Volume.apply({"master": 10, "effects": 10})


# The match itself hands on its events and asks for its own cues.
func _modes(t: Check) -> void:
	var front := Front.new()
	front.save_folder = FOLDER
	Sound._root().add_child(front)
	front.start("two")
	var game: Node = front.running
	game.step([0, 0])
	game.sounds.frame(false, null)
	t.equal(game.sounds.played, ["round_opens"] as Array[String], "a round opens")
	game.session.state.fighters[1].health = 0
	game.step([0, 0])
	game.sounds.frame(false, null)
	t.equal(game.sounds.played, ["round_won"] as Array[String], "and is won")
	for i: int in game.ROUND_END:
		game.step([0, 0])
	game.sounds.frame(false, null)
	t.equal(game.sounds.played, ["round_opens"] as Array[String], "the next one opens")
	Sound._done(front)


static func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	return event
