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
	_mashing(t)


static func _struck(kit: Kit) -> bool:
	return kit.kinds("final_stroke") == 1


func _scene(t: Check) -> void:
	for skip: bool in [false, true]:
		var kit := Offer._offer()
		kit.input()
		var length: int = int(kit.rules.fighters[0].final_ticks)
		t.equal(length, 300, "Itsuki's lasts five seconds")
		# Jump pressed afresh by each, again and again, through the first second.
		var at: int = 0
		while length - int(kit.state.scene_left) < 60:
			var jump: int = InputWord.JUMP if at % 6 < 3 else 0
			kit.tick(0, jump | InputWord.HORIZONTAL, jump)
			at += 1
		t.equal(int(kit.state.scene_left), length - 60, "Jump does not skip its first second")
		var fighter: Dictionary = kit.state.fighters[1]
		t.equal([fighter.action, fighter.health], [Reactions.DAZED, 0], "nothing moves")
		kit.run(6)
		if skip:
			for who: int in 2:
				var again: Dictionary = kit.state.duplicate(true)
				var words: Array = [0, 0]
				words[who] = InputWord.JUMP
				Match.advance(again, kit.rules, words)
				t.equal(int(again.scene_left), 0, "after it, player %d may skip" % (who + 1))
			kit.tick(0, 0, InputWord.JUMP)
		else:
			kit.run(int(kit.state.scene_left) - 1)
			t.equal([kit.state.phase, int(kit.state.scene_left)], [Rounds.FINISH, 1],
					"it lasts its whole length")
			kit.run(1)
		t.equal(kit.state.scene_by, [0, 0], "no scene is left marked")
		t.equal([kit.kinds("final_end"), kit.kinds("round_end"), kit.kinds("final_fall")], [1, 1, 0],
				"once")
		kit.run(int(kit.rules.combat.round_close_ticks))
		t.equal(kit.state.phase, Rounds.OVER, "as usual")
		kit.tick(0, InputWord.JUMP)
		t.equal([kit.state.final_by, kit.state.final_left], [-1, 0], "a new match begins with nothing of it")
		for one: Dictionary in kit.state.fighters:
			t.equal([one.offered, one.asked, one.felled], [0, 0, 0], "nor does either fighter")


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
		# The tick on which the swing ended was the first of the 180.
		t.equal(int(kit.state.final_left), 179, move + ": counted from the first free tick")
		var ticks: int = 1
		while kit.state.phase == Rounds.FINISH and ticks < 400:
			kit.tick()
			ticks += 1
		t.equal(ticks, 180, "%s: 180 ticks of it" % move)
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


# Every tick done again from a copy of the state: a stroke taken and skipped, one
# asked for while still swinging, and an offer let pass.
func _rewind(t: Check) -> void:
	_replayed(t, 60, 1)
	_replayed(t, 18, 1)
	_replayed(t, 700, 0)


func _replayed(t: Check, asked_at: int, strokes: int) -> void:
	var kit := Kit.new()
	kit.setup()
	var words: Array = []
	var states: Array = []
	Attacks.begin(kit.state.fighters[0], kit.state.fighters[1], "Straight Cut", true)
	for i: int in 800:
		var mine: int = 0
		if i >= asked_at and i < asked_at + 2:
			mine = InputWord.DOWN
		elif i >= asked_at + 3 and i < asked_at + 6:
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
	t.equal([different, kit.kinds("final_stroke"), kit.kinds("round_end")], [0, strokes, 1],
			"a rewind to any tick goes the same way, asked at %d" % asked_at)


# Presses that never stop hold off neither the time nor a request.
func _mashing(t: Check) -> void:
	for button: int in [InputWord.HORIZONTAL, InputWord.THROW, InputWord.JUMP]:
		var kit := Kit.new()
		kit.setup()
		kit.kill(0, "First Wind")
		for i: int in 600:
			kit.tick(0, button if i % 5 == 0 else 0)
		t.equal([kit.kinds("final_fall"), kit.kinds("round_end")], [1, 1],
				"the loser falls though %d is pressed all along" % button)
	var kit := Kit.new()
	kit.setup()
	kit.kill(0, "Straight Cut")
	kit.input()
	var began: int = 0
	for i: int in 120:
		kit.tick(0, InputWord.HORIZONTAL if i % 5 == 0 else 0)
		if _struck(kit):
			began = i + 1
			break
	t.ok(began > 0 and began < 60, "a request is met as the killing blow ends: %d" % began)
