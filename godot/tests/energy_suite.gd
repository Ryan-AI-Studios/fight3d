# The bar: what fills it, what it pays for, what carries over, and the limit of
# a combo that used it.
extends RefCounted

const Check := preload("res://tests/check.gd")
const EnergyKit := preload("res://tests/energy_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Rounds := preload("res://sim/rounds.gd")
const Hud := preload("res://ui/fight_hud.gd")

const D2: int = Kit.G | Kit.L

var s := EnergyKit.new()
var k: Kit = s.k


func run(t: Check) -> void:
	_gains(t)
	_not_enough(t)
	_spent_at_once(t)
	_drawn_breath(t)
	_chip(t)
	_limit(t)
	_carry(t)
	_shown(t)


func _bars() -> Array:
	return [k.fighter(0).energy, k.fighter(1).energy]


func _gains(t: Check) -> void:
	t.equal([Match.new_state(k.rules).fighters[0].energy, k.rules.combat.energy_segment * 3],
			[100, 300], "one of three segments at the start")
	s.start(15000, 100, 100)
	k.hold(InputWord.VERTICAL)
	k.hold(0, 0, 40)
	t.equal(_bars(), [106, 104], "a hit: 6 for landing it, 4 for taking it")
	s.start(15000, 100, 100)
	k.hold(InputWord.VERTICAL, Kit.G)
	k.hold(0, Kit.G, 40)
	t.equal(_bars(), [100, 104], "a block: 4 for the one blocking")
	s.start(15000, 100, 100)
	k.hold(InputWord.VERTICAL)
	k.hold(0, 0, 9)
	k.hold(0, D2)
	k.hold(0, 0, 40)
	t.equal(_bars(), [100, 115], "a Deflect: 15")
	s.start(8000, 100, 100)
	k.hold(InputWord.THROW)
	k.hold(0, 0, 60)
	t.equal(_bars(), [106, 104], "a throw counts as a hit")
	s.start(15000, 298, 299)
	k.hold(InputWord.VERTICAL)
	k.hold(0, 0, 40)
	t.equal(_bars(), [300, 300], "never past three segments")


func _not_enough(t: Check) -> void:
	for case: Array in [["Horizon", 99], ["Drawn Breath", 0], ["Eye of the Storm", 299]]:
		s.start(12000, case[1])
		s.press(case[0])
		var held: int = s.word(case[0])
		k.hold(held, 0, 20)
		t.equal([s.events("no_energy").size(), k.fighter(0).attack, k.fighter(0).energy],
				[1, "", case[1]], "%s with %d: said once, and nothing else comes out" % case)
	# Pressed together with a sword's button, it does not become that either.
	s.start(12000, 0)
	k.hold(s.word("Horizon") | InputWord.VERTICAL)
	k.hold(0, 0, 10)
	t.equal(k.fighter(0).attack, "", "nor the cut pressed with it")
	s.start(12000, 0)
	s.press("Loose Wind")
	t.equal(k.fighter(0).attack, "Loose Wind", "the small one costs nothing")


func _spent_at_once(t: Check) -> void:
	s.start(15000, 150)
	s.press("Horizon")
	t.equal([k.fighter(0).attack, k.fighter(0).energy], ["Horizon", 50], "spent as it begins")
	s.start(12000, 150)
	s.press("Horizon", 0, InputWord.VERTICAL)
	k.hold(0, 0, 60)
	t.equal([s.events("beam").size(), k.fighter(0).energy], [0, 54],
			"and not given back when it is struck out of it")


func _drawn_breath(t: Check) -> void:
	for player: int in 2:
		s.start(15000, 100, 100)
		s.press("Drawn Breath", player)
		t.equal([k.fighter(player).attack, k.fighter(player).energy], ["Drawn Breath", 0],
				"player %d draws it for a segment" % (player + 1))
		t.equal(s.until("launch"), 14, "it launches on its tick 15")
	# The Energy combo of the fighter's page connects.
	s.start(15000, 100)
	s.press("Drawn Breath")
	# The combo's length as each hit lands: a combo that dropped starts at 1 again.
	var counted: Array[int] = []
	for button: int in [InputWord.HORIZONTAL, InputWord.HORIZONTAL, InputWord.VERTICAL]:
		for i: int in 80:
			var f: Dictionary = k.fighter(0)
			var before: String = f.queued if f.queued != "" else f.attack
			k.hold(button if i % 2 == 0 else 0)
			_count(counted)
			var now: String = f.queued if f.queued != "" else f.attack
			if now != before and now != "":
				break
	for i: int in 90:
		k.hold(0)
		_count(counted)
	t.equal(counted, [1, 2, 3, 4], "in one combo that never drops")
	var hits: Array = s.events("hit")
	var dealt: int = 1000 - int(k.fighter(1).health)
	print("Energy combo: %d hits, %d damage" % [hits.size(), dealt])
	t.equal(hits.map(func(e: Dictionary) -> String: return e.move),
			["Drawn Breath", "First Wind", "Second Wind", "Falling Leaf"], "the launch leads into the string")


func _count(counted: Array[int]) -> void:
	if s.events("hit").size() > counted.size():
		counted.append(int(k.fighter(1).combo_hits))


func _chip(t: Check) -> void:
	s.start(15000, 100)
	s.press("Drawn Breath", 0, Kit.G)
	k.hold(0, Kit.G, 40)
	t.equal([s.events("block").size(), k.fighter(1).health], [1, 989], "a tenth gets through a guard")
	s.start(15000, 100)
	k.fighter(1).health = 3
	s.press("Drawn Breath", 0, Kit.G)
	k.hold(0, Kit.G, 40)
	t.equal([k.fighter(1).health, k.state.phase], [1, "fight"], "and never ends a round")
	s.start(15000, 100)
	k.hold(InputWord.VERTICAL, Kit.G)
	k.hold(0, Kit.G, 40)
	t.equal(k.fighter(1).health, 1000, "a sword's cut does nothing to a guard")


func _limit(t: Check) -> void:
	var combat: Dictionary = k.rules.combat
	for spent: int in 2:
		s.start(15000, 100)
		var target: Dictionary = k.fighter(1)
		target.action = "stagger"
		target.stun = 90
		target.combo_hits = 1
		target.combo_damage = 320
		if spent == 1:
			s.press("Drawn Breath")
		else:
			k.hold(InputWord.VERTICAL)
		k.hold(0, 0, 30)
		t.equal([target.combo_damage, target.combo_energy],
				[[333, 0], [320 + 95, 1]][spent], "the higher limit applies to a combo that used the bar")
	s.start(15000, 100)
	k.fighter(1).combo_energy = 1
	k.hold(0)
	t.equal(k.fighter(1).combo_energy, 0, "a free fighter's next combo starts without it")
	t.equal(combat.combo_damage_limit_energy, 500, "the higher limit")


func _carry(t: Check) -> void:
	for over: int in 2:
		s.start(12000, 270, 30)
		k.state.phase = Rounds.CLOSING
		k.state.phase_ticks = 1
		if over == 1:
			k.state.wins = [3, 0]
		k.hold(0)
		if over == 1:
			k.hold(InputWord.JUMP)
		t.equal([k.state.phase, k.state.round], [["opening", 2], ["opening", 1]][over],
				"and the next round has started")
		t.equal(_bars(), [[270, 30], [100, 100]][over],
				["the bar carries into the next round", "a new match starts it again"][over])
	# Free Practice has no rounds, and fills it again with the health.
	s.start(12000, 0, 0)
	k.rules.combat.endless = 1
	k.hold(0, 0, int(k.rules.combat.endless_refill_ticks))
	t.equal(_bars(), [300, 300], "practice refills the bar")
	k.rules.combat.endless = 0


# Three segments under each health bar.
func _shown(t: Check) -> void:
	var hud := Hud.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	hud.build([1000, 1000], ["A", "B"], [Color.BLUE, Color.RED])
	s.start(12000, 150, 300)
	hud.update(k.state)
	t.equal([hud.energy_shown(0), hud.energy_shown(1)], [[1.0, 0.5, 0.0], [1.0, 1.0, 1.0]],
			"a segment and a half, and a full bar")
	hud.free()
