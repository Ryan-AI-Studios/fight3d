# The edges of throws and Deflect: up attacks, getting up, the deflected
# attacker's ways out, lows and the data's own limits.
extends "res://tests/defense_suite.gd"

const CombatSchema := preload("res://data/combat_schema.gd")


func run(t: Check) -> void:
	_up_and_rising(t)
	_more(t)


func _up_and_rising(t: Check) -> void:
	# An up attack is grabbed until it leaves the ground, and missed from then.
	var name: String = ""
	for move: Dictionary in s.moves.values():
		if move.direction == "up" and move.string == 1 and name == "":
			name = move.name
	var off: int = k.rules.combat.up_off_ground_from
	for case: Array in [[17 - off + 1, false], [17 - off + 4, true]]:
		_start()
		k.hold(T)
		k.hold(0, 0, case[0] - 2)
		k.hold(0, s.press(name))
		k.hold(0, 0, 19 - case[0])
		t.equal(not _events("grab").is_empty(), case[1],
				"%s begun on tick %d of the throw" % [name, case[0]])
	# Up from the floor: no grab for 8 ticks, and then there is one.
	var seen: Dictionary = {}
	for wait: int in range(0, 16):
		_start()
		k.fighter(1).action = "rise"
		k.fighter(1).action_tick = int(k.rules.combat.rise_ticks) - wait
		k.hold(T)
		var up: int = 0
		var grabbed: int = 0
		for tick: int in range(2, 21):
			if up == 0 and k.fighter(1).action != "rise":
				up = k.state.tick
			k.hold(0, 0)
			if up == 0 and k.fighter(1).action != "rise":
				up = k.state.tick
			if grabbed == 0 and not _events("grab").is_empty():
				grabbed = k.state.tick
		var expected: int = maxi(17, up + 9)
		t.equal(grabbed, expected if expected <= 18 else 0, "up on tick %d" % up)
		seen[grabbed] = true
	t.equal(seen.size(), 3, "caught at once, a tick late, and not at all")


func _more(t: Check) -> void:
	# A deflected attacker can still break the throw.
	_start(12000)
	k.hold(H)
	k.hold(0, 0, 6)
	k.hold(0, D2)
	k.hold(0, 0, 16)
	k.hold(0, T)
	while _events("grab").is_empty() and k.state.tick < 80:
		k.hold(0)
	k.hold(T)
	k.hold(0, 0, 3)
	t.equal([_events("escape", 0).size(), k.fighter(0).health], [1, 1000],
			"a deflected attacker can escape the throw")
	# A throw beats the one answer too.
	_start(12000)
	k.hold(H)
	k.hold(0, 0, 6)
	k.hold(0, D2)
	while _events("deflected").is_empty():
		k.hold(0)
	k.hold(0, 0, 9)
	k.hold(0, T)
	k.hold(0, 0, 12)
	k.hold(D1)
	k.hold(0, 0, 6)
	t.equal(_events("grab", 1).size(), 1, "a throw catches the counter-Deflect")
	var low: String = ""
	for move: Dictionary in s.moves.values():
		if move.height == "low" and move.string == 1 and move.direction not in ["air", "run"] \
				and low == "":
			low = move.name
	var began: int = s.begin(low, 12000)
	k.hold(0, 0, int(s.moves[low].start) - 6)
	k.hold(0, D2)
	s.contact(began)
	k.hold(0, 0, 6)
	t.equal([_events("deflected", 1).size(), k.fighter(1).health], [1, 1000],
			"a Deflect catches a low (%s)" % low)
	var bad: Dictionary = k.rules.combat.duplicate(true)
	bad.deflect_last = 1
	t.ok("deflect_last" in CombatSchema.check(bad), "a Deflect cannot end before it begins")

