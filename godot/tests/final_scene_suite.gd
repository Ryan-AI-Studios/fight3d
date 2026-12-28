# The Final Stroke's end: the held scene, the fall when it is not taken, and that
# a rewind finds nothing missing.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/final_kit.gd")
const Offer := preload("res://tests/final_stroke_suite.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Rounds := preload("res://sim/rounds.gd")
const Reactions := preload("res://sim/reactions.gd")
const Attacks := preload("res://sim/attacks.gd")


func run(t: Check) -> void:
	_scene(t)
	_time(t)
	_rewind(t)


static func _struck(kit: Kit) -> bool:
	return kit.kinds("final_stroke") == 1


func _scene(t: Check) -> void:
	for skip: bool in [false, true]:
		var kit := Offer._offer()
		kit.input()
		var length: int = int(kit.rules.fighters[0].final_ticks)
		t.equal(length, 300, "Itsuki's lasts five seconds")
		# One of the ticks is the one the request was read on.
		kit.run(20, 0, InputWord.HORIZONTAL, InputWord.JUMP)
		kit.run(1)
		t.ok(int(kit.state.scene_left) > length - 40, "Jump does not skip its first second")
		var fighter: Dictionary = kit.state.fighters[1]
		t.equal([fighter.action, fighter.health], [Reactions.DAZED, 0], "nothing moves")
		kit.run(60)
		if skip:
			kit.tick(0, 0, InputWord.JUMP)
			t.equal(int(kit.state.scene_left), 0, "after it, either player may skip")
		else:
			kit.run(int(kit.state.scene_left))
		t.equal([kit.state.phase, kit.state.wins, kit.state.fighters[1].action],
				[Rounds.CLOSING, [3, 2], Reactions.FALL], "then the match closes")
		t.equal([kit.kinds("final_end"), kit.kinds("round_end"), kit.kinds("final_fall")], [1, 1, 0],
				"once")
		kit.run(int(kit.rules.combat.round_close_ticks))
		t.equal(kit.state.phase, Rounds.OVER, "as usual")
		kit.tick(0, InputWord.JUMP)
		t.equal([kit.state.final_by, kit.state.final_left, kit.state.final_armed,
				kit.state.fighters[0].offered, kit.state.fighters[0].asked, kit.state.fighters[0].felled],
				[-1, 0, 0, 0, 0, 0], "a new match begins with nothing of it")


# Nothing done, the loser falls 180 ticks after the winner could first move,
# however long the killing blow took to recover from.
func _time(t: Check) -> void:
	var kit := Kit.new()
	var slowest: String = ""
	var most: int = 0
	for name: String in kit.rules.fighters[0].moves:
		var move: Dictionary = kit.rules.fighters[0].moves[name]
		if move.kind in ["horizontal", "vertical", "kick"] and move.direction != "air" \
				and name != "Eye of the Storm" and int(move.total) > most:
			most = move.total
			slowest = name
	for move: String in ["Heel", slowest]:
		kit.setup()
		kit.kill(0, move)
		var busy: int = 0
		while kit.state.fighters[0].attack != "" or int(kit.state.freeze) > 0:
			t.equal(int(kit.state.final_left), 180, move + ": no time runs while still swinging")
			kit.tick()
			busy += 1
			if busy > 200 or kit.state.final_left != 180:
				break
		var ticks: int = 0
		while kit.state.phase == Rounds.FINISH and ticks < 400:
			kit.tick()
			ticks += 1
		t.ok(ticks >= 178 and ticks <= 181, "%s: 180 ticks of it, %d" % [move, ticks])
		t.equal([kit.state.phase, kit.state.fighters[1].action, kit.kinds("final_fall"),
				kit.kinds("round_end")], [Rounds.CLOSING, Reactions.FALL, 1, 1], "then the loser falls")
		kit.run(40)
		t.equal(kit.state.fighters[1].action, Reactions.LIE, "and stays down")
	# Too late.
	kit = Offer._offer()
	kit.run(200)
	kit.input()
	kit.run(30)
	t.ok(not _struck(kit), "an input after the time does nothing")
	# Pressed on the last moments.
	kit = Offer._offer()
	kit.run(int(kit.state.final_left) - 8)
	kit.input()
	kit.run(5)
	t.ok(_struck(kit), "one made just in time counts")


# Every tick of an offer and its scene, done again from a copy of the state.
func _rewind(t: Check) -> void:
	var kit := Kit.new()
	kit.setup()
	var words: Array = []
	var states: Array = []
	Attacks.begin(kit.state.fighters[0], kit.state.fighters[1], "Straight Cut", true)
	for i: int in 800:
		var mine: int = 0
		if i >= 60 and i < 62:
			mine = InputWord.DOWN
		elif i >= 63 and i < 66:
			mine = kit.word(0, true, InputWord.ENERGY)
		var other: int = InputWord.JUMP if i == 200 else 0
		states.append(var_to_bytes(kit.state))
		words.append([mine, other])
		kit.tick(0, mine, other)
	var different: int = 0
	for i: int in words.size():
		var again: Dictionary = bytes_to_var(states[i])
		Match.advance(again, kit.rules, words[i])
		var next: PackedByteArray = states[i + 1] if i + 1 < states.size() else var_to_bytes(kit.state)
		different += int(var_to_bytes(again) != next)
	t.equal([different, kit.kinds("final_stroke"), kit.kinds("round_end")], [0, 1, 1],
			"a rewind to any tick goes the same way")
