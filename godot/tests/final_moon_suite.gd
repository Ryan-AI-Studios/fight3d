# Up You Go: whose scene is played, and what is left of the beaten one.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Game := preload("res://tests/final_game.gd")
const MatchView := preload("res://view/match_view.gd")
const InputWord := preload("res://sim/input_word.gd")
const Rounds := preload("res://sim/rounds.gd")
const Moon := preload("res://view/final/moon_scene.gd")
const FinalSounds := preload("res://view/sound/final_sounds.gd")


func run(t: Check) -> void:
	var models: bool = MatchView.models
	MatchView.models = false
	var g := Game.new()
	await _pairs(t, g)
	await _skipped_and_rewound(t, g)
	await _heard(t, g)
	g.end()
	MatchView.models = models


func _there(g: Game, player: int) -> bool:
	return (g.game.view.body(player) as Node3D).visible


func _moon(g: Game) -> Node3D:
	return g.game.view.final._shows["Shihou"]


func _start(g: Game, pair: Array, winner: int) -> void:
	g.front.fighters.chosen.assign(pair)
	g.begin()
	g.offer(winner)
	g.stroke(winner)


func _pairs(t: Check, g: Game) -> void:
	for pair: Array in [["itsuki", "itsuki"], ["itsuki", "shihou"], ["shihou", "itsuki"],
			["shihou", "shihou"]]:
		for winner: int in 2:
			var label: String = "%s wins, player %d" % [pair[winner], winner + 1]
			var moon: bool = pair[winner] == "shihou"
			_start(g, pair, winner)
			t.ok(int(g.state().scene_left) > 0, label + ": the scene plays")
			g.frames(Moon.MOON + 5)
			t.equal(_moon(g)._moon.visible, moon, label + ": the moon is this one's alone")
			g.frames(320)
			t.equal(_there(g, 1 - winner), not moon, label + ": the beaten one afterwards")
			t.ok(_there(g, winner), label + ": the winner stays")
			t.equal(_moon(g).small_moon().visible, moon, label + ": the moon stays in the sky")
			t.ok(_moon(g).night() == 0.0, label + ": by day")
			await g.leave()
			g.begin()
			g.frames(2)
			t.ok(_there(g, 0) and _there(g, 1), label + ": both are back in the next match")
			await g.leave()


func _skipped_and_rewound(t: Check, g: Game) -> void:
	_start(g, ["shihou", "itsuki"], 0)
	g.frames(Moon.CLOUDS + 20)
	var during: Dictionary = g.state().duplicate(true)
	t.ok(_there(g, 1) and _moon(g).night() > 0.9, "on the way up by night")
	g.words[0] = InputWord.JUMP
	g.frames(2)
	g.words[0] = 0
	t.equal(int(g.state().scene_left), 0, "skipped")
	t.ok(not _there(g, 1), "skipped, the beaten one is gone all the same")
	t.ok(_moon(g).night() > 0.8, "and the night does not lift at once: %.2f" % _moon(g).night())
	g.frames(60)
	t.ok(_moon(g).night() == 0.0 and _moon(g).small_moon().visible, "it lifts and the moon stays")
	g.game.view.draw_between(during, during, 1.0)
	t.ok(_there(g, 1), "rewound into the scene, he is there again")
	var early: Dictionary = during.duplicate(true)
	early.tick = 1
	early.scene_left = 0
	early.scene_by = [0, 0]
	early.phase = Rounds.FIGHT
	g.game.view.draw_between(early, early, 1.0)
	t.ok(_there(g, 1) and not _moon(g).small_moon().visible, "and before it, there is no moon")
	await g.leave()


func _heard(t: Check, g: Game) -> void:
	_start(g, ["shihou", "itsuki"], 0)
	var sounds := FinalSounds.new()
	var names: Array = []
	for i: int in 340:
		g.frames()
		sounds.stops(g.state(), g.game.session.rules)
		for cue: Array in sounds.cues:
			names.append(cue[0])
	t.equal(names, Moon.SOUNDS.map(func(entry: Array) -> String: return entry[1]),
			"its own sounds in turn, and no thud afterwards")
	await g.leave()
