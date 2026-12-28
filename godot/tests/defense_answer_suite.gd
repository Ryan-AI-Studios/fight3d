# The one answer a deflected attacker has, and a Deflect in the air.
extends "res://tests/defense_suite.gd"


func run(t: Check) -> void:
	_answer(t)
	_in_the_air(t)


# Player 1 attacks and is deflected; player 2 follows up with a Straight Cut and
# player 1 answers this many ticks into the stagger.
func _answered(t: Check, wait: int) -> void:
	_start(15000)
	k.hold(H)
	k.hold(0, 0, 6)
	k.hold(0, D2)
	_until(t, func() -> bool: return not _events("deflected").is_empty())
	k.hold(0, 0, 9)
	k.hold(0, V)
	k.hold(0, 0, wait)
	k.hold(D1)


func _answer(t: Check) -> void:
	# The cut lands on its tick 17.
	for wait: int in range(5, 18):
		_answered(t, wait)
		k.hold(0, 0, 40)
		var into: int = 17 - (wait + 2) + 1
		t.equal(_events("deflected", 0).size(), int(into >= 1 and into <= 7),
				"an answer %d ticks before the hit" % (into - 1))
	_answered(t, 12)
	k.hold(0, 0, 20)
	t.equal([k.fighter(1).action, k.fighter(0).action], ["stagger", "idle"],
			"an answer that works turns it round")
	# One that catches nothing costs: free at the later of the two.
	for wait: int in [0, 14]:
		_start(60000)
		k.hold(H)
		k.fighter(0).action = "stagger"
		k.fighter(0).attack = ""
		k.fighter(0).action_tick = 0
		k.fighter(0).stun = 26
		k.fighter(0).parried = 1
		k.fighter(0).answer = 1
		k.hold(0, 0, wait)
		k.hold(D1)
		var more: int = 0
		more = _until(t, func() -> bool: return k.fighter(0).action != "stagger")
		t.equal(more + wait + 1, maxi(26, wait + 25) + 1, "a failed answer on tick %d" % (wait + 1))
	# Only once: a second press, timed to catch the cut, is not an answer.
	_answered(t, 0)
	k.hold(0, 0, 11)
	t.equal(k.fighter(0).action, "stagger", "still held after an answer too soon")
	k.hold(D1)
	k.hold(0, 0, 30)
	t.equal([_events("deflected", 0).size(), k.fighter(0).health < 1000], [0, true],
			"there is one answer and no second")
	_early_press(t)


# A press made during the attack that is then deflected does not spend the answer;
# one made in the freeze that follows does.
func _early_press(t: Check) -> void:
	for late: bool in [false, true]:
		_start(15000)
		k.hold(H)
		k.hold(0, 0, 6)
		k.hold(0, D2)
		var pressed: bool = late
		for i: int in 40:
			if not _events("deflected").is_empty():
				break
			# Pressed again and again, so that one is remembered at the Deflect.
			k.hold(0 if late or i % 2 == 0 else D1)
			pressed = pressed or not (late or i % 2 == 0)
		t.ok(pressed, "the answer was pressed in time to count")
		t.equal(_events("deflected", 1).size(), 1, "deflected")
		if late:
			k.hold(D1)
		k.hold(0, 0, 12)
		t.equal(k.fighter(0).answer, 0 if late else 1, "the answer after a press %s" % (
				"in the freeze" if late else "before the Deflect"))


# Deflected in the air, the attacker falls straight down and serves it there.
func _in_the_air(t: Check) -> void:
	_start(15000)
	k.hold(J)
	k.hold(0, 0, 10)
	k.hold(H)
	k.hold(0, D2, 1)
	for i: int in 12:
		if not _events("deflected").is_empty():
			break
		k.hold(0)
	t.equal(_events("deflected", 1).size(), 1, "an air attack can be deflected")
	var x: int = k.fighter(0).x
	var launched: bool = false
	k.hold(0, 0, 9)
	for i: int in 80:
		if int(k.fighter(0).y) <= 0:
			break
		k.hold(0)
		launched = launched or k.fighter(0).action != "stagger"
	t.equal([launched, k.fighter(0).x, k.fighter(0).y, k.fighter(0).action], [false, x, 0, "stagger"],
			"it drops where it was and staggers on the ground")
	# A jump high enough to outlast the stagger still ends it on the ground.
	_start(15000)
	k.fighter(0).action = "stagger"
	k.fighter(0).action_tick = 0
	k.fighter(0).stun = 26
	k.fighter(0).parried = 1
	k.fighter(0).y = 200000
	k.fighter(0).gravity = k.rules.combat.gravity
	k.fighter(0).rise = 0
	k.hold(0, 0, 40)
	t.ok(int(k.fighter(0).y) > 0 and k.fighter(0).action == "stagger", "held while in the air")
	_until(t, func() -> bool: return int(k.fighter(0).y) == 0, 0, 200)
	k.hold(0, 0, 2)
	t.equal(k.fighter(0).action, "idle", "and free once down")
