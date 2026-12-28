# The sounds of the Final Stroke: each at its tick of the scene, cut by a skip,
# and the thud of a fall let pass, which no event tells of.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/final_kit.gd")
const LastLine := preload("res://view/final/final_scene.gd")
const FinalSounds := preload("res://view/sound/final_sounds.gd")
const MatchSounds := preload("res://view/sound/match_sounds.gd")
const Scene := preload("res://view/final/final_scene.gd")
const Daze := preload("res://view/final/daze.gd")
const InputWord := preload("res://sim/input_word.gd")

var _sounds: FinalSounds
var _heard: Array = []
var _cut: Array[String] = []


func run(t: Check) -> void:
	_scene(t)
	_skipped(t)
	_let_pass(t)


func _offer(winner: int = 0) -> Kit:
	_sounds = FinalSounds.new()
	_heard = []
	_cut = []
	var kit := Kit.new()
	kit.setup(winner)
	kit.kill(winner, "Straight Cut")
	_listen(kit, 1, winner, 0)
	kit.settle(winner)
	return kit


func _listen(kit: Kit, ticks: int, winner: int = 0, word: int = 0) -> void:
	for i: int in ticks:
		kit.tick(winner, word)
		var left: int = kit.state.scene_left
		_cut.append_array(_sounds.stops(kit.state, kit.rules))
		for cue: Array in _sounds.cues:
			_heard.append([cue[0], int(kit.rules.fighters[winner].final_ticks) - left if left > 0 else -1])


func _scene(t: Check) -> void:
	var kit: Kit = _offer()
	kit.input()
	_listen(kit, 500)
	var wanted: Array = []
	for entry: Array in LastLine.SOUNDS:
		wanted.append([entry[1], entry[0]])
		t.ok(MatchSounds.PRIORITY.has(entry[1]), "%s is read with the others" % entry[1])
	t.equal(_heard, wanted, "each at its tick, once, and no thud after")
	t.equal(_cut, [] as Array[String], "nothing cut off")
	t.ok(Scene.CLICK > int(wanted[-2][1]) and Scene.CLICK == int(wanted[-1][1]), "the click is last")


func _skipped(t: Check) -> void:
	var kit: Kit = _offer()
	kit.input()
	_listen(kit, 100)
	_listen(kit, 2, 0, InputWord.JUMP)
	var names: Array = LastLine.SOUNDS.map(func(entry: Array) -> String: return entry[1])
	t.equal(Array(_cut), names, "a skip cuts them all off")


func _let_pass(t: Check) -> void:
	var kit: Kit = _offer()
	var fell: int = -1
	var thud: int = -1
	for i: int in 400:
		_listen(kit, 1)
		if fell < 0 and kit.state.phase != "finish":
			fell = kit.state.tick
		if thud < 0 and not _heard.is_empty():
			thud = kit.state.tick
	t.equal(_heard.map(func(cue: Array) -> String: return cue[0]), ["knockdown"], "one thud")
	t.equal(thud - fell, int(Daze.LANDS), "as the body lands")
