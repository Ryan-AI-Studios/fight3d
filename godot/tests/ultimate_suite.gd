# Eye of the Storm: a first strike like any other, and on a hit a held scene
# with the clock stopped, then its damage.
extends RefCounted

const Check := preload("res://tests/check.gd")
const EnergyKit := preload("res://tests/energy_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Match := preload("res://sim/match.gd")
const StateHash := preload("res://session/state_hash.gd")
const Session := preload("res://session/session.gd")
const InputWord := preload("res://sim/input_word.gd")

var s := EnergyKit.new()
var k: Kit = s.k


func run(t: Check) -> void:
	_first_strike(t)
	_scene(t)
	_limit(t)
	_both(t)
	_ends_a_round(t)
	_skipped(t)
	_replayed(t)


# Brought to the hit: the scene has just begun.
func _strike(player: int = 0, mine: int = 300) -> void:
	s.start(20000, mine, mine)
	s.press("Eye of the Storm", player)
	s.until("ultimate", 0, 0, 30)


func _first_strike(t: Check) -> void:
	for guard: Array in [[Kit.G, "block"], [0, "miss"]]:
		s.start(20000 if guard[1] == "block" else 60000)
		s.press("Eye of the Storm", 0, guard[0])
		k.hold(0, guard[0], 80)
		t.equal([s.events("ultimate").size(), s.events("block").size(), k.fighter(0).energy,
				k.state.scene_left, k.fighter(1).health],
				[0, int(guard[1] == "block"), 0, 0, 1000], "%s: no scene, the bar is spent" % guard[1])
	s.start(20000)
	s.press("Eye of the Storm")
	k.hold(0, 0, 9)
	k.hold(0, Kit.G | Kit.L)
	k.hold(0, 0, 30)
	t.equal([s.events("deflected").size(), s.events("ultimate").size()], [1, 0],
			"its strike can be deflected")


func _scene(t: Check) -> void:
	for player: int in 2:
		_strike(player)
		var other: Dictionary = k.fighter(1 - player)
		t.equal([k.state.scene_left, other.health, k.state.tick], [300, 1000, 16],
				"the strike lands on tick 16 and starts the scene")
		var clock: int = k.state.clock
		var places: Array = [k.fighter(0).x, k.fighter(1).x]
		var tick: int = k.state.tick
		# Everything pressed meanwhile is ignored, and not remembered for after.
		k.hold(InputWord.VERTICAL | Kit.R, InputWord.VERTICAL | Kit.L, 299)
		t.equal([k.state.clock, [k.fighter(0).x, k.fighter(1).x], other.health, k.state.tick],
				[clock, places, 1000, tick + 299], "held: no clock, no movement, no damage yet")
		k.hold(InputWord.VERTICAL | Kit.R, InputWord.VERTICAL | Kit.L)
		t.equal([k.state.scene_left, other.health, other.action, s.events("ultimate_end").size()],
				[0, 600, "fall", 1], "after 300 ticks, 400 damage and down (player %d)" % (player + 1))
		t.equal([k.fighter(player).action, k.fighter(player).attack], ["idle", ""],
				"and the striker is free")
		k.hold(InputWord.VERTICAL | Kit.R, InputWord.VERTICAL | Kit.L, 3)
		t.equal(k.fighter(player).attack, "", "nothing held through the scene comes out")


func _limit(t: Check) -> void:
	s.start(20000)
	var target: Dictionary = k.fighter(1)
	target.action = "stagger"
	target.stun = 90
	target.combo_hits = 1
	target.combo_damage = 250
	s.press("Eye of the Storm")
	k.hold(0, 0, 320)
	t.equal([s.events("ultimate").size(), target.health], [1, 750],
			"it obeys the limit: 250 more, to 500")


func _both(t: Check) -> void:
	s.start(20000, 300, 300)
	k.hold(EnergyKit.U, EnergyKit.U)
	k.hold(0, 0, 320)
	t.equal([s.events("ultimate").size(), s.events("ultimate_end").size(), k.fighter(0).health,
			k.fighter(1).health], [2, 1, 600, 600], "two on the same tick: one scene, both hit")


func _ends_a_round(t: Check) -> void:
	for player: int in 2:
		s.start(20000, 300, 300)
		k.fighter(1 - player).health = 300
		# The time runs out on the strike's own tick.
		k.state.clock = 16
		s.press("Eye of the Storm", player)
		k.hold(0, 0, 314)
		t.equal([k.state.phase, k.state.clock, k.state.scene_left], ["fight", 0, 1],
				"no round closes in the middle of a scene")
		k.hold(0, 0, 2)
		t.equal([k.state.phase, k.state.winner, k.fighter(1 - player).health], ["closing", player, 0],
				"the scene ends the round")


func _skipped(t: Check) -> void:
	for endless: int in 2:
		k.rules.combat.endless = endless
		_strike()
		k.hold(0, 0, 3)
		k.hold(Kit.J)
		t.equal(k.state.scene_left == 0, endless == 1, "Jump skips it in Free Practice only")
		if endless == 1:
			t.equal(k.fighter(1).health, 600, "with the same damage")
	k.rules.combat.endless = 0


# The same from a copy taken in the middle, and with one player's inputs late.
func _replayed(t: Check) -> void:
	for name: String in ["Horizon", "Eye of the Storm"]:
		s.start(20000 if name != "Horizon" else 40000)
		var begin: Dictionary = k.state.duplicate(true)
		var words: Array = []
		for i: int in 400:
			words.append([s.word(name) if i == 0 else 0,
					(Kit.U if i > 30 and i < 34 else 0) if name == "Horizon" else
					(Kit.G if i > 60 and i % 7 == 0 else 0)])
		var states: Array = []
		for pair: Array in words:
			Match.advance(k.state, k.rules, pair)
			states.append(StateHash.of(k.state))
		for middle: int in [20, 40, 150]:
			var again: Dictionary = begin.duplicate(true)
			for i: int in middle:
				Match.advance(again, k.rules, words[i])
			var copy: Dictionary = again.duplicate(true)
			for i: int in range(middle, words.size()):
				Match.advance(copy, k.rules, words[i])
			t.equal(StateHash.of(copy), states.back(), "%s: replayed from tick %d" % [name, middle])
		# Rewound: the first player's words arrive 5 ticks late.
		var session := Session.new(k.rules, begin)
		var replayed: int = 0
		for i: int in words.size():
			session.advance([Session.UNKNOWN, words[i][1]])
			if i >= 5:
				replayed += maxi(session.correct(i - 5, 0, words[i - 5][0]), 0)
		for i: int in range(words.size() - 5, words.size()):
			session.correct(i, 0, words[i][0])
		t.equal(StateHash.of(session.state), states.back(), "%s: rewound to the same end" % name)
		t.ok(replayed >= 5,
				"%s: the guess was wrong and was replayed, %d ticks" % [name, replayed])
