# An attack whose scene leaves the other lying: every choice on getting up comes
# at the same tick as after a fall, and nobody stands anywhere else.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")

const ULTIMATE: int = InputWord.ULTIMATE
const MOUNTAIN: String = "Five Finger Mountain"
## Ticks after the scene's end from which the struck player holds a word.
const FROM: Array[int] = [0, 1, 10, 19, 20, 21, 30, 59, 60]
const PLAYED: int = 110


func run(t: Check) -> void:
	var lying := Kit.new(["shihou", "itsuki"])
	var falling := Kit.new(["shihou", "itsuki"])
	falling.rules = falling.rules.duplicate(true)
	falling.rules.fighters[0].moves[MOUNTAIN].lies = 0
	t.equal(lying.rules.fighters[0].moves[MOUNTAIN].lies, 1, "the mountain leaves him lying")
	var chosen: Dictionary = {}
	for height: int in [0, 6000]:
		for word: int in [0, Kit.U, Kit.D, Kit.G]:
			for from: int in FROM:
				var was: Array = _played(falling, word, from, height)
				var now: Array = _played(lying, word, from, height)
				t.equal(now, was, "word %d from tick %d, %d up" % [word, from, height])
				for entry: Array in now:
					chosen[entry[1][3]] = true
	t.ok(chosen.has("roll") and chosen.has("rise") and chosen.has("idle"), "every choice was taken")
	_scene(lying)
	t.equal([lying.fighter(1).action, lying.fighter(1).action_tick < 1], ["lie", true],
			"he is down as the scene ends")
	var saved: Dictionary = lying.state.duplicate(true)
	lying.hold(0, 0, 90)
	var first: int = hash(lying.state)
	lying.state = saved
	lying.hold(0, 0, 90)
	t.equal(hash(lying.state), first, "rewound across the end of the fall's ticks")
	_rewind_the_end(t, lying)
	_itsuki(t)


# To the scene's end, or short of it by some ticks.
func _scene(k: Kit, short: int = 0) -> void:
	_strike(k)
	for i: int in 60:
		if int(k.state.scene_left) != 0:
			break
		k.hold(0)
	k.hold(0, 0, int(k.state.scene_left) - short)


func _strike(k: Kit) -> void:
	k.reset()
	k.place(0, -10000, 0)
	k.place(1, 10000, 0)
	k.fighter(0).energy = int(k.rules.combat.energy_segments) * int(k.rules.combat.energy_segment)
	k.hold(ULTIMATE)


func _rewind_the_end(t: Check, k: Kit) -> void:
	_strike(k)
	k.hold(0, 0, 200)
	t.ok(int(k.state.scene_left) > 0, "saved inside the scene")
	var saved: Dictionary = k.state.duplicate(true)
	k.hold(0, Kit.U, 250)
	t.equal(int(k.state.scene_left), 0, "and held past its end")
	var first: int = hash(k.state)
	k.state = saved
	k.hold(0, Kit.U, 250)
	t.equal(hash(k.state), first, "rewound from inside the scene")


# Both fighters at each tick after the scene, with the
# ticks a scene's lie spends below 1 told as the fall they stand for.
func _played(k: Kit, word: int, from: int, height: int) -> Array:
	_scene(k, 1)
	k.fighter(1).y = height
	k.hold(0)
	var fall: int = k.rules.combat.fall_ticks
	var out: Array = []
	for tick: int in PLAYED:
		var row: Array = []
		for f: Dictionary in k.state.fighters:
			var action: String = f.action
			var at: int = f.action_tick
			if action == "lie" and at < 1:
				action = "fall"
				at += fall
			row.append([f.x, f.y, f.z, action, at, f.health])
		out.append(row)
		k.hold(0, word if tick >= from else 0)
	return out


func _itsuki(t: Check) -> void:
	var k := Kit.new(["itsuki", "shihou"])
	_scene(k)
	t.equal([k.fighter(1).action, k.fighter(1).action_tick], ["fall", 1], "Itsuki's still fells")
