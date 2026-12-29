# A body in the air has nothing to stop it: from the blow that sends him up, or
# meets him there, until he lands, a fighter keeps going back.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const Flight := preload("res://view/model/flight.gd")
const Reactions := preload("res://sim/reactions.gd")
const Stance := preload("res://tests/stance_kit.gd")
const Echo := preload("res://tests/echo_kit.gd")
const Fx := preload("res://sim/fx.gd")

## The least a fighter in the air goes back in a tick, in the open.
const LEAST: int = 200


func run(t: Check) -> void:
	_launched(t)
	_hit_again(t)
	_out_of_a_jump(t)
	_off_the_staff(t)
	_easy_combo(t)
	_by_the_copy(t)
	_drawn_coming_down(t)


func _launched(t: Check) -> void:
	for case: Array in [["itsuki", "Rising Moon"], ["itsuki", "Drawn Breath"],
			["shihou", "Skyhook"], ["shihou", "Root and Branch"]]:
		var k := _begin(case[0], case[1], 14000)
		_follow(t, k, case[1], Reactions.LAUNCHED)


# Met again on the way up, high, and low on the way down.
func _hit_again(t: Check) -> void:
	for case: Array in [["itsuki", "Rising Moon", "First Wind"],
			["shihou", "Skyhook", "Lazy Swing"]]:
		for wanted: Array in [[1, 6000], [1, 9000], [-1, 9000], [-1, 6000], [-1, 3000]]:
			var k := _begin(case[0], case[1], 14000)
			var begun: bool = false
			var hit: bool = false
			for i: int in 200:
				var his: Dictionary = k.fighter(1)
				if not begun and his.action == Reactions.LAUNCHED \
						and signi(int(his.rise)) == wanted[0] and (int(his.y) - int(wanted[1])) * wanted[0] >= 0:
					begun = true
					_strike(k, case[2])
				k.hold(0)
				if int(k.fighter(1).air_hits) == 1:
					hit = true
					break
			var label: String = "%s again %s at %d" % [case[2],
					"rising" if wanted[0] > 0 else "falling", wanted[1]]
			t.ok(hit, label + " lands")
			if hit:
				_follow(t, k, label, Reactions.LAUNCHED)


func _out_of_a_jump(t: Check) -> void:
	var k := Kit.new()
	var found: bool = false
	for late: int in 24:
		k.reset()
		k.place(0, -7000, 0)
		k.place(1, 7000, 0)
		Attacks.begin(k.fighter(0), k.fighter(1), "First Wind", true)
		for i: int in 60:
			k.hold(0, Kit.J if i == late else 0)
			if k.fighter(1).action == Reactions.FALL:
				break
		found = k.fighter(1).action == Reactions.FALL and int(k.fighter(1).y) > 0
		if found:
			break
	t.ok(found, "a jumper is struck out of the air")
	if found:
		_follow(t, k, "struck out of a jump", Reactions.FALL)


func _off_the_staff(t: Check) -> void:
	var s := Stance.new("itsuki", 1)
	s.apart(14000)
	s.climb()
	s.attack("Straight Cut")
	for i: int in 40:
		if s.me().action == Reactions.FALL:
			break
		s.k.hold(0)
	# His height up there is drawn, not ruled: y stays 0 all the way down.
	var off: bool = s.me().action == Reactions.FALL and int(s.me().off_perch) > 0
	t.ok(off, "knocked off the staff")
	if off:
		_follow(t, s.k, "off the staff", Reactions.FALL)


# How far he is drawn as landing: not at all on the way up, and no step when a
# blow meets him, at the top or falling.
func _drawn_coming_down(t: Check) -> void:
	for case: Array in [["at the top", 0, 0.0], ["falling", 20, 1.0]]:
		var before: float = Flight._coming({"y": 5000, "rise": -40 * int(case[1]), "gravity": 40,
				"air_hits": 0, "action_tick": 30, "down_fell": 0})
		var after: float = Flight._coming({"y": 5000, "rise": 800, "gravity": 54, "air_hits": 1,
				"action_tick": 0, "down_fell": case[1]})
		t.equal([before, after], [case[2], case[2]], "struck %s, drawn as before" % case[0])
	# Popped up a little near the floor, he is down in five ticks.
	t.equal(Flight._coming({"y": 0, "rise": -410, "gravity": 82, "air_hits": 0,
			"action_tick": 30, "down_fell": 0}), 1.0, "settled by the floor after a short fall")
	_struck_twice(t)


# A second blow soon after one that found him falling, as the stone copy's can:
# what was still left of the first fall is not forgotten.
func _struck_twice(t: Check) -> void:
	var k := _begin("itsuki", "Rising Moon", 14000)
	for i: int in 200:
		if int(k.fighter(1).rise) < -600:
			break
		k.hold(0)
	_strike(k, "First Wind")
	k.hold(0)
	var first: int = k.fighter(1).down_fell
	for i: int in 40:
		if k.state.freeze == 0:
			break
		k.hold(0)
	k.hold(0, 0, 3)
	_strike(k, "First Wind")
	k.hold(0)
	var left: int = 8 - int(k.fighter(1).down_since)
	t.ok(int(k.fighter(1).air_hits) == 2 and first >= 8 and left > 0
			and int(k.fighter(1).down_fell) == left,
			"struck again: %d ticks past the top, then %d" % [first, k.fighter(1).down_fell])


func _begin(who: String, move: String, distance: int) -> Kit:
	var k := Kit.new([who, who])
	k.reset()
	k.place(0, -distance / 2, 0)
	k.place(1, distance / 2, 0)
	k.fighter(0).energy = 30000
	Attacks.begin(k.fighter(0), k.fighter(1), move, true)
	for i: int in 60:
		k.hold(0)
		if k.fighter(1).action == Reactions.LAUNCHED:
			break
	return k


# The attacker, set down beside him with the blow about to go live.
func _strike(k: Kit, move: String) -> void:
	var mine: Dictionary = k.fighter(0)
	k.place(0, int(k.fighter(1).x) - 11000, int(k.fighter(1).z))
	mine.facing = 0
	mine.action = "idle"
	mine.attack = ""
	Attacks.begin(mine, k.fighter(1), move, true)
	mine.attack_tick = int(k.rules.fighters[0].moves[move].start) - 1


# Each fighter's easy combo by its own presses, from the launch until he lies.
func _easy_combo(t: Check) -> void:
	for who: String in ["itsuki", "shihou"]:
		var names: Array[String] = [who, who]
		var k := Kit.new(names)
		k.reset()
		k.place(0, -7000, 0)
		k.place(1, 7000, 0)
		var moves: Dictionary = k.rules.fighters[0].moves
		var route: Array = k.rules.fighters[0].easy_combo
		Attacks.begin(k.fighter(0), k.fighter(1), route[0], true)
		for i: int in 60:
			k.hold(0)
			if k.fighter(1).action == Reactions.LAUNCHED:
				break
		var at: Array = [0]
		var pressed: Callable = func(i: int) -> int:
			var mine: Dictionary = k.fighter(0)
			var next: int = at[0] + 1
			if next >= route.size():
				return 0
			if mine.queued == route[next] or mine.attack == route[next] and int(mine.attack_tick) == 1:
				at[0] = next
				return 0
			var button: int = ["H", "V", "K"].find(moves[route[next]].input.split(" ")[-1])
			return (1 << (4 + button)) if i % 2 == 0 else 0
		_follow(t, k, who + "'s easy combo", Reactions.LAUNCHED, pressed)
		t.equal(int(k.fighter(1).air_hits), route.size() - 1, "every hit of it landed")


# The stone copy's blow sends him away from the copy, wherever Shihou stands:
# here the copy is on the far side, so that is toward Shihou.
func _by_the_copy(t: Check) -> void:
	var s := Echo.new("itsuki", 0)
	s.apart(14000)
	var foe: Dictionary = s.foe()
	foe.merge({"action": Reactions.LAUNCHED, "action_tick": 10, "y": 8000, "rise": 0, "gravity": 40,
			"down_by": Reactions.LAUNCH}, true)
	s.me().merge({"echo": 100, "echo_move": "Lazy Swing", "echo_x": int(foe.x) + 11000, "echo_z": 0,
			"echo_facing": Fx.HALF_TURN, "echo_tick": int(s.moves()["Lazy Swing"].start) - 1}, true)
	s.k.place(0, -Echo.FAR, 0)
	s.hold(0)
	t.ok(int(s.foe().air_hits) == 1 and not s.events("hit").is_empty()
			and s.events("hit")[0].get("echo", false), "the copy hits him in the air")
	_follow(t, s.k, "struck by the copy", Reactions.LAUNCHED, Callable(), -1)


# Watches him down: the least he goes back in a tick of the game, and that the
# push is over when he is.
func _follow(t: Check, k: Kit, label: String, action: String, word := Callable(),
		way: int = 1) -> void:
	var least: int = 1 << 30
	var ticks: int = 0
	for i: int in 300:
		if k.fighter(1).action != action:
			break
		var frozen: bool = k.state.freeze > 0
		var x: int = k.fighter(1).x
		k.hold(word.call(i) if word.is_valid() else 0)
		# The tick that lays him down belongs to the lying.
		if k.fighter(1).action != action:
			break
		if not frozen:
			least = mini(least, (int(k.fighter(1).x) - x) * way)
			ticks += 1
	t.ok(ticks > 3 and least >= LEAST, "%s: %d ticks down, at least %d back in each" % [label,
			ticks, least])
	t.equal(int(k.fighter(1).push_ticks), 0, label + ": no push is left once he is down")
