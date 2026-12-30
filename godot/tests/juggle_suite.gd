# Knockdown and getting up, launches and air hits, combo scaling and limits,
# and the heights attacks reach.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const Combo := preload("res://sim/combo.gd")
const Contact := preload("res://sim/contact.gd")
const Fx := preload("res://sim/fx.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const K: int = InputWord.KICK
const EASY: Array = ["Rising Moon", "First Wind", "Second Wind", "Falling Leaf"]

var s := Strike.new()
var k: Kit = s.k


func run(t: Check) -> void:
	_knockdown(t)
	_get_up(t)
	_launch(t)
	_air_hits(t)
	_scaling(t)
	_easy_combo(t)
	t.equal(s.error, "", "every move could be performed")
	_heights(t)


# Lays player 2 down with Slide and returns when they are lying.
func _lay() -> void:
	var began: int = s.begin("Slide", 15000)
	s.contact(began)
	while k.fighter(1).action != "lie" and k.state.tick < 80:
		k.hold(0)


# Ticks in each action until player 2 is free, holding the word once lying.
func _down_times(word: int) -> Dictionary:
	var began: int = s.begin("Slide", 15000)
	s.contact(began)
	var times: Dictionary = {}
	for i: int in 200:
		var frozen: bool = k.state.freeze > 0
		k.hold(0, word if k.fighter(1).action == "lie" else 0)
		if frozen:
			continue
		var action: String = k.fighter(1).action
		if action == "idle":
			break
		times[action] = int(times.get(action, 0)) + 1
	return times


func _knockdown(t: Check) -> void:
	var times: Dictionary = _down_times(0)
	# The first frozen tick after contact belongs to the fall.
	t.equal(times, {"fall": 20, "lie": 40, "rise": 14}, "falls 20, lies 40, rises 14")
	t.equal(_down_times(Kit.G), {"fall": 20, "lie": 1, "rise": 14}, "Guard gets up on the spot")
	for word: int in [Kit.U, Kit.D]:
		t.equal(_down_times(word), {"fall": 20, "lie": 1, "roll": 16, "rise": 14},
				"up or down rolls first")


func _get_up(t: Check) -> void:
	_lay()
	var z: int = k.fighter(1).z
	var path: int = 0
	for i: int in 16:
		var before: Array = [k.fighter(1).x, k.fighter(1).z]
		k.hold(0, Kit.U if i == 0 else 0)
		path += Fx.isqrt((int(k.fighter(1).x) - int(before[0])) ** 2
				+ (int(k.fighter(1).z) - int(before[1])) ** 2)
	t.ok(absi(path - 12000) <= 30, "a roll covers 120 cm, got %d" % path)
	t.ok(k.fighter(1).z < z, "up rolls into the screen")
	_lay()
	# Wait for player 1 to be free while player 2 still lies, then swing there.
	while k.fighter(0).attack != "" and k.fighter(1).action == "lie":
		k.hold(0)
	s.apart(9000)
	k.hold(H)
	var swung_while: String = ""
	for i: int in 40:
		k.hold(0)
		var f: Dictionary = k.fighter(0)
		if f.attack == "First Wind" and Contact.is_live(f, k.rules):
			swung_while += k.fighter(1).action + " "
	t.equal(swung_while, "lie lie lie ", "the swing was live while they lay there")
	t.equal(k.events.filter(func(e: Dictionary) -> bool: return e.kind == "hit").size(), 1,
			"nothing hits a fallen fighter")


func _launch(t: Check) -> void:
	var began: int = s.begin("Rising Moon", 15000)
	s.contact(began)
	var peak: int = 0
	var ticks: int = 0
	var rose: int = 0
	while k.fighter(1).action == "launched" and ticks < 100:
		var frozen: bool = k.state.freeze > 0
		k.hold(0)
		if not frozen and k.fighter(1).y > 0:
			ticks += 1
		if k.fighter(1).y > peak:
			peak = k.fighter(1).y
			rose = ticks
	# 980 up, pulled 40 down each tick: 125 cm after 25, down on tick 50.
	t.equal([peak, rose, ticks], [12500, 25, 49], "the launch's peak and time in the air")
	t.equal([k.fighter(1).action, k.fighter(1).y], ["lie", 0], "lands lying")


# Keeps player 2 hanging in the air until player 1 may act.
func _hang() -> void:
	while k.fighter(0).attack != "" or k.state.freeze > 0:
		k.hold(0)
		k.fighter(1).y = 8000
		k.fighter(1).rise = 0


func _air_hits(t: Check) -> void:
	var began: int = s.begin("Rising Moon", 15000)
	s.contact(began)
	for hit: int in 3:
		_hang()
		var target: Dictionary = k.fighter(1)
		target.y = 8000
		s.apart(12000)
		var gravity: int = target.gravity
		# What is left of the launch's own push is not this hit's.
		target.push_ticks = 0
		k.hold(H)
		while k.fighter(1).air_hits == hit and k.state.tick < 400:
			k.hold(0)
			if k.fighter(1).air_hits == hit:
				k.fighter(1).y = 8000
				k.fighter(1).rise = 0
		t.equal(k.fighter(1).rise, 800 - 150 * hit, "upward speed after air hit %d" % (hit + 1))
		t.equal(k.fighter(1).gravity, gravity + 14, "and gravity rises")
		var push: Array = [k.fighter(1).push_left, k.fighter(1).push_ticks]
		t.ok(push[1] > 8 and push[0] == 300 * int(push[1]),
				"and it drifts away at 3 cm a tick until it lands: %s" % [push])


func _scaling(t: Check) -> void:
	var target: Dictionary = {"health": 1000, "combo_hits": 0, "combo_damage": 0, "combo_energy": 0}
	var dealt: Array = []
	for i: int in 5:
		dealt.append(Combo.deal(target, k.rules.combat, 60, false, 100))
	t.equal(dealt, [60, 54, 42, 30, 21], "the five hits of a combo")
	target = {"health": 1000, "combo_hits": 0, "combo_damage": 0, "combo_energy": 0}
	for i: int in 5:
		Combo.deal(target, k.rules.combat, 200, true, 100)
	t.equal([target.combo_damage, target.health], [333, 667], "stops dealing damage at 333")
	target = {"health": 20, "combo_hits": 0, "combo_damage": 0, "combo_energy": 0}
	Combo.deal(target, k.rules.combat, 100, false, 100)
	t.equal(target.health, 0, "health stops at zero")
	# A fifth hit ends it: nothing touches the target until they can act.
	s.begin("First Wind", 15000)
	k.fighter(1).combo_hits = 5
	k.hold(0, 0, 20)
	t.equal(k.fighter(1).health, 950, "a free fighter's old count does not protect them")
	s.begin("First Wind", 15000)
	k.fighter(1).action = "stagger"
	k.fighter(1).stun = 100
	k.fighter(1).combo_hits = 5
	k.hold(0, 0, 20)
	t.equal(k.fighter(1).health, 1000, "after five hits a staggered fighter cannot be touched")
	s.begin("First Wind", 15000)
	k.hold(0, 0, 80)
	t.equal([k.fighter(1).combo_hits, k.fighter(1).combo_damage], [0, 0],
			"a combo ends once the target can act")


func _easy_combo(t: Check) -> void:
	t.equal(k.rules.fighters[0].easy_combo, EASY, "the page's easy combo is listed")
	for distance: int in [9000, 12000, 15000, 18000]:
		var hits: Array = s.route(EASY, distance)
		t.equal(hits.map(func(e: Dictionary) -> String: return e.move), EASY,
				"the easy combo from %d" % distance)
		t.equal(1000 - int(k.fighter(1).health), 75 + 45 + 35 + 43, "and its damage")


# Player 1 presses their move lead ticks after player 2 presses theirs.
func _timed(mine: String, theirs: String, lead: int, distance: int) -> int:
	k.reset()
	s.apart(distance)
	var word: int = s.press(theirs)
	# Player 2's left is toward.
	if s.moves[theirs].direction in ["toward", "run"]:
		word = (word & ~Kit.R) | Kit.L
	for tick: int in 50:
		k.hold(s.press(mine) if tick == maxi(lead, 0) else 0, word if tick == maxi(-lead, 0) else 0)
	return k.events.filter(func(e: Dictionary) -> bool: return e.kind == "hit" and e.who == 0).size()


func _heights(t: Check) -> void:
	# Ankle Tap goes live on its tick 15. Begun 7 ticks after it, Heaven
	# Splitter is then on tick 8 and off the ground; 8 ticks after, on tick 7.
	t.equal(_timed("Ankle Tap", "Heaven Splitter", -7, 13000), 0, "an up attack avoids lows")
	t.equal(_timed("Ankle Tap", "Heaven Splitter", -8, 13000), 1, "but not before tick 8")
	# Too far for a kick to reach back, near enough for First Wind.
	t.equal(_timed("First Wind", "Ankle Tap", 0, 20000), 0, "a down kick ducks under highs")
	t.equal(_timed("First Wind", "Heel", 0, 20000), 1, "a plain kick does not")
	# A jumper is over a low; a duck is under a high; a running kick ducks too.
	k.reset()
	s.apart(12000)
	k.hold(Strike.K | Kit.D, Kit.J)
	k.hold(0, Kit.G, 16)
	t.equal(k.events.filter(func(e: Dictionary) -> bool: return e.kind in ["hit", "block"]).size(), 0,
			"a jump goes over a low")
	k.reset()
	k.hold(Kit.R, 0, 20)
	k.hold(Strike.K)
	k.hold(0, 0, 8)
	t.ok(Contact.is_ducking(k.fighter(0), k.rules), "a running kick is low in the body from tick 6")
	k.hold(0, 0, 25)
	t.ok(not Contact.is_ducking(k.fighter(0), k.rules), "until its last live tick")
	k.reset()
	var target: Dictionary = k.fighter(1)
	target.action = "launched"
	var rules: Dictionary = k.rules
	for case: Array in [[11250, "First Wind", true], [11251, "First Wind", false],
			[17250, "Rising Moon", true], [17251, "Rising Moon", false],
			[17250, "Leaping Arc", true], [17251, "Leaping Arc", false]]:
		target.y = case[0]
		s.apart(12000)
		var attacker: Dictionary = k.fighter(0)
		attacker.attack = case[1]
		attacker.attack_tick = rules.fighters[0].moves[case[1]].start
		var seen: Dictionary = Contact.find(k.state, rules, 0)
		t.equal(not seen.is_empty(), case[2], "%s at a middle of %d" % [case[1], int(case[0]) + 8750])
