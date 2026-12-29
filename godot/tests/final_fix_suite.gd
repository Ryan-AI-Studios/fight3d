# Small faults of the Final Stroke's look, each held down.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Game := preload("res://tests/final_game.gd")
const MatchView := preload("res://view/match_view.gd")
const Daze := preload("res://view/final/daze.gd")
const MoonShow := preload("res://view/final/moon_show.gd")
const Ring := preload("res://view/final/ring.gd")
const ScenePose := preload("res://view/scene_pose.gd")
const Rounds := preload("res://sim/rounds.gd")
const Loader := preload("res://data/loader.gd")


func run(t: Check) -> void:
	_fall_from_sway(t)
	_ring(t)
	_blade(t)
	var models: bool = MatchView.models
	MatchView.models = false
	var g := Game.new()
	await _half_speed_ends(t, g)
	await _early_end(t, g)
	await _backed_again(t, g)
	await _left_behind(t, g)
	g.end()
	MatchView.models = models


# Whenever in its sway the time runs out, the fall starts from the same pose.
func _fall_from_sway(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	var state: Dictionary = {"final_left": 0, "fighters": [{"action_tick": 82}]}
	var from: Dictionary = Daze.swaying(state, rules, 0, 1.75)
	var to: Dictionary = Daze.falling(0.0, rules, 1.75)
	for key: String in ["hip", "hand", "blade", "lean"]:
		t.ok(is_equal_approx(from[key], to[key]) if from[key] is float
				else (from[key] as Vector3).is_equal_approx(to[key]),
				"no snap in %s: %s to %s" % [key, from[key], to[key]])


func _ring(t: Check) -> void:
	var ring := Ring.new()
	ring.lay(Vector3.ZERO, 2.5, true, 1.0)
	var mesh: Mesh = ring.mesh
	ring.lay(Vector3.ONE, 2.5, false, 1.0)
	t.ok(mesh != null and ring.mesh == mesh, "the ring's mesh is made once for a reach")
	ring.free()


func _blade(t: Check) -> void:
	for pair: Array in [[Vector3.UP, Vector3.DOWN], [Vector3.UP, Vector3.RIGHT]]:
		var from: Dictionary = ScenePose.key(1.7, Vector3.ZERO, pair[0], 0.4, 0.0, 0.0, Vector2.ZERO,
				Vector2.ZERO)
		var to: Dictionary = from.duplicate()
		to.blade = pair[1]
		var half: Vector3 = ScenePose.mix(from, to, 0.5).blade
		t.ok(is_equal_approx(half.length(), 1.0), "half way the blade has its direction: %s" % half)
		t.ok((ScenePose.mix(from, to, 1.0).blade as Vector3).is_equal_approx(pair[1]), "and arrives")


func _half_speed_ends(t: Check, g: Game) -> void:
	for case: String in ["scene", "over"]:
		g.begin()
		g.offer()
		g.frames(2)
		t.ok(g.game._slow_left > 0, "slowed as it is offered")
		if case == "scene":
			g.state().scene_left = 100
		else:
			g.state().phase = Rounds.OVER
		# Two frames, as one of a slowed pair runs no tick.
		g.frames(2)
		t.equal(g.game._slow_left, 0, "no longer: " + case)
		await g.leave()


# Over before the dimming had come in, it lifts from where it was.
func _early_end(t: Check, g: Game) -> void:
	g.begin()
	g.offer()
	g.frames(6)
	var final: Node3D = g.game.view.final
	var level: float = final.shown("dim")
	g.state().final_left = 0
	var most: float = 0.0
	for i: int in 40:
		g.frames()
		most = maxf(most, final.shown("dim"))
	t.equal(str(final.after.became), "fell", "the offer ran out")
	t.ok(level > 0.0 and most <= level + 0.05, "no darker than it had got: %.3f after %.3f" % [most, level])
	final._dusted = true
	final._shows["Itsuki"]._backed = true
	final._warming = true
	final.clear()
	t.equal([final._dusted, final._shows["Itsuki"]._backed, final._warming], [false, false, false],
			"cleared for the next match")
	await g.leave()


# A second playing of the Last Line stills the cloth again, with no clear() between.
func _backed_again(t: Check, g: Game) -> void:
	g.begin()
	g.offer()
	g.stroke()
	g.frames(10)
	var show: Node3D = g.game.view.final._shows["Itsuki"]
	t.ok(show._was_playing, "the Last Line is playing")
	show._backed = true
	for i: int in 400:
		g.frames()
		if not show._was_playing:
			break
	t.equal([show._was_playing, show._backed], [false, false], "reset as the scene ends")
	await g.leave()


# Drawn outside the scene, the moon's picture keeps nothing of the last one.
func _left_behind(t: Check, g: Game) -> void:
	g.begin()
	var show := MoonShow.new()
	g.game.view.add_child(show)
	for since: float in [-1.0, 1000.0]:
		show._shot = 2
		show._night = 1.0
		show._left_at = 1.0
		show.draw(g.game.view, g.state(), 1.0, true, since, 1.0, {})
		t.equal([show._shot, show._night], [0, 0.0], "nothing left, %.0f ticks after" % since)
	show.draw(g.game.view, g.state(), 1.0, true, -1.0, 1.0, {})
	t.equal(show._left_at, 0.0, "nothing to lift from")
	await g.leave()

