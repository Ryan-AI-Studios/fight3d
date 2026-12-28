# Sounds at the edges of what a match does: a restart, and a sound made at the
# very middle of the arena.
extends RefCounted

const Sound := preload("res://tests/sound_suite.gd")
const MatchSounds := preload("res://view/sound/match_sounds.gd")
const Loader := preload("res://data/loader.gd")
const Check := preload("res://tests/check.gd")
const SoundPlayer := preload("res://view/sound/sound_player.gd")


# Three files of a sound, the first of which cannot be read.
class Broken:
	extends SoundPlayer

	func _there(path: String) -> bool:
		return not path.ends_with("_4.wav")

	func _stream_of(path: String) -> AudioStream:
		return null if path.ends_with("_1.wav") else AudioStreamWAV.new()


func run(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	_restart(t, rules)
	_middle(t, rules)
	var player := Broken.new()
	t.equal(player.variants("hit").size(), 2, "one unreadable file does not silence the others")
	player.free()


func _restart(t: Check, rules: Dictionary) -> void:
	var sounds: MatchSounds = Sound._sounds()
	var block: Dictionary = Sound._event(1, "block")
	sounds.observe([block], Sound._state(rules), rules)
	sounds.frame(false, null)
	sounds.clear()
	t.equal(sounds.played, [] as Array[String], "a restart forgets what was played")
	sounds.observe([block], Sound._state(rules), rules)
	sounds.frame(false, null)
	t.equal(sounds.played, ["block"] as Array[String], "and hears the same id again")
	Sound._done(sounds)


# The arena's middle is a place like any other: off the screen's middle when the
# camera looks elsewhere. The rounds' own sounds stay in the middle.
func _middle(t: Check, rules: Dictionary) -> void:
	var camera := Camera3D.new()
	Sound._root().add_child(camera)
	camera.position = Vector3(3.0, 1.0, 6.0)
	var voice_of := func(event: Dictionary) -> float:
		var sounds: MatchSounds = Sound._sounds()
		sounds.observe([event], Sound._state(rules), rules)
		sounds.frame(false, camera)
		var x: float = (sounds.player.get_child(0) as AudioStreamPlayer2D).position.x
		Sound._done(sounds)
		return x
	var middle: float = camera.get_viewport().get_visible_rect().size.x * 0.5
	var dash: float = voice_of.call(Sound._event(1, "dash"))
	t.ok(is_equal_approx(dash, camera.unproject_position(Vector3.ZERO).x) and dash < middle - 10.0,
			"a dash there is heard from where it is on screen (%.0f of %.0f)" % [dash, middle])
	t.ok(is_equal_approx(voice_of.call(Sound._event(1, "round_start")), middle),
			"a round opens in the middle")
	Sound._done(camera)
