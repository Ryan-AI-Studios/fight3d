# The computer and the practice dummy with Energy: each level uses it, a beam
# and a wind are answered, and a deflecting dummy sends the wind back.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Kit := preload("res://tests/computer_kit.gd")
const Strikes := preload("res://tests/energy_kit.gd")
const Dummy := preload("res://modes/practice/dummy.gd")
const Computer := preload("res://modes/computer/computer.gd")
const Check := preload("res://tests/check.gd")

const TRIES: int = 40


func run(t: Check) -> void:
	_uses(t)
	_answers(t, "Horizon", 80000, 40)
	_answers(t, "Loose Wind", 60000, 60)
	_dummy(t)
	_waits_guarded(t)
	_thrown_off(t)
	_dummy_sees_past_a_shot(t)


func _uses(t: Check) -> void:
	for level: String in ["easy", "normal", "hard"]:
		var kit := Kit.new()
		kit.series(level, level, 6)
		var shots: int = 0
		var spent: int = 0
		for used: Dictionary in kit.used:
			shots += int(used.get("Loose Wind", 0))
			spent += int(used.get("Horizon", 0)) + int(used.get("Drawn Breath", 0))
		t.ok(shots > 0 and spent > 0, "%s uses Energy (%d free, %d paid)" % [level, shots, spent])


# Player 1 does nothing but the one move, from far off, at a Hard computer. A
# beam is to be got out of the way of; a guarded wind is an answer too.
func _answers(t: Check, name: String, distance: int, least: int) -> void:
	var untouched: int = 0
	var fired: int = 0
	var deflected: int = 0
	for i: int in TRIES:
		var kit := Kit.new()
		var computer: Callable = kit.computer("hard", i + 1, 1)
		var s := Strikes.new()
		s.start(distance, 300, 0)
		var events: Array = []
		for tick: int in 120:
			var word: int = s.word(name) if tick == 1 else 0
			var before: int = s.k.events.size()
			s.k.hold(word, computer.call(s.k.state))
			events.append_array(s.k.events.slice(before))
		var met: Array = events.filter(
				func(e: Dictionary) -> bool: return e.kind in ["hit", "block"] and e.move == name) \
				if name == "Horizon" else events.filter(
				func(e: Dictionary) -> bool: return e.kind == "hit" and e.who == 0)
		# A throw that never left is no answer to anything.
		var left: bool = events.any(func(e: Dictionary) -> bool:
				return e.kind == ("beam" if name == "Horizon" else "projectile") and e.who == 0)
		fired += int(left)
		untouched += int(left and met.is_empty())
		deflected += events.filter(func(e: Dictionary) -> bool: return e.kind == "shot_deflected").size()
	print("%s: fired %d, untouched %d, deflected %d" % [name, fired, untouched, deflected])
	t.ok(fired > TRIES / 2 and untouched * 100 >= fired * least,
			"Hard answers %s (%d of %d)" % [name, untouched, fired])
	if name == "Loose Wind":
		t.ok(deflected > 0, "and deflects it at times")


func _dummy(t: Check) -> void:
	for distance: int in [30000, 50000, 80000]:
		var s := Strikes.new()
		var dummy := Dummy.new()
		s.start(distance, 100, 100)
		dummy.use("deflect", s.k.rules)
		s.press("Loose Wind")
		for i: int in 120:
			s.k.hold(0, dummy.word(s.k.state, s.k.rules))
		t.ok(not s.events("shot_deflected").is_empty() and s.events("hit").is_empty(),
				"a deflecting dummy meets the wind from %d" % distance)


# A state shown unchanged for a while, so that the computer's late sight of it
# catches up.
func _show(computer: Computer, state: Dictionary, ticks: int, answer: String = "") -> Array[int]:
	var words: Array[int] = []
	for i: int in ticks:
		state.tick = int(state.tick) + 1
		if answer != "":
			computer._energy._answer = answer
		words.append(computer.word(state))
	return words


# Waiting for the moment to deflect a shot is no reason to take a cut.
func _waits_guarded(t: Check) -> void:
	var guarded: int = 0
	for i: int in 20:
		var s := Strikes.new()
		s.start(16000, 0, 0)
		var computer := Computer.new(s.k.rules, "hard", i + 1, 1)
		var state: Dictionary = s.k.state
		var speed: int = s.k.rules.fighters[0].moves["Loose Wind"].speed
		# Ten ticks off once seen, however late.
		var away: int = speed * (10 + int(computer.mind.sight.delay)) \
				+ int(s.k.rules.movement.body_radius)
		state.projectiles.append({"who": 0, "move": "Loose Wind", "x": int(state.fighters[1].x) - away,
				"y": 8750, "z": 0, "vx": speed, "vz": 0})
		state.fighters[0].attack = "Rising Cut" if s.k.rules.fighters[0].moves.has("Rising Cut") \
				else s.k.rules.fighters[0].moves.keys()[0]
		state.fighters[0].action = "attack"
		state.fighters[0].attack_tick = 2
		var words: Array[int] = _show(computer, state, int(computer.mind.sight.delay) + 1, "deflect")
		guarded += int(words.back() & InputWord.GUARD != 0)
	t.ok(guarded > 0, "it still meets a cut while a shot is on its way")


# A throw cut short never becomes a shot, and the next one is decided afresh.
func _thrown_off(t: Check) -> void:
	var s := Strikes.new()
	s.start(60000, 0, 0)
	var computer := Computer.new(s.k.rules, "hard", 1, 1)
	var wait: int = int(computer.mind.sight.delay) + 2
	s.k.state.fighters[0].attack = "Loose Wind"
	s.k.state.fighters[0].action = "attack"
	s.k.state.fighters[0].attack_tick = 1
	_show(computer, s.k.state, wait)
	t.ok(computer._energy._shot > computer.mind.sight.shots, "the throw is waited on as a shot")
	s.k.state.fighters[0].action = "idle"
	s.k.state.fighters[0].attack = ""
	s.k.state.fighters[0].attack_tick = 0
	_show(computer, s.k.state, wait)
	t.equal(computer._energy._shot, computer.mind.sight.shots, "no shot is left being waited for")


func _dummy_sees_past_a_shot(t: Check) -> void:
	var s := Strikes.new()
	s.start(16000, 100, 100)
	var dummy := Dummy.new()
	dummy.use("deflect", s.k.rules)
	var state: Dictionary = s.k.state
	state.projectiles.append({"who": 0, "move": "Loose Wind", "x": -80000, "y": 8750, "z": 0,
			"vx": 1500, "vz": 0})
	var name: String = s.k.rules.fighters[0].moves.keys()[0]
	state.fighters[0].attack = name
	state.fighters[0].attack_tick = int(s.k.rules.fighters[0].moves[name].start) - 3
	t.ok(dummy.word(state, s.k.rules) != 0, "a shot far off does not hide the cut before it")
