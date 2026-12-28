# Shihou has no Final Stroke yet: a match he takes closes with no offer, by his
# Ultimate, by a blow or after an Ultimate that did not take it. With a scene
# forced on him, as he will have one, his Ultimate still earns no offer; nor does
# a blow traded with it.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const Rounds := preload("res://sim/rounds.gd")
const Attacks := preload("res://sim/attacks.gd")

const MOUNTAIN: String = "Five Finger Mountain"


func run(t: Check) -> void:
	_with_a_scene(t)
	_traded(t)
	for who: int in 2:
		var k := _match_point(who)
		_press(k, who, InputWord.ULTIMATE)
		_closes(t, k, who, "by the Ultimate, player %d" % who)
		k = _match_point(who)
		_press(k, who, InputWord.HORIZONTAL)
		_closes(t, k, who, "by a blow, player %d" % who)
		k = _match_point(who)
		k.fighter(1 - who).health = 1000
		_press(k, who, InputWord.ULTIMATE)
		var played: bool = false
		for i: int in 600:
			k.hold(0)
			played = played or int(k.state.scene_left) > 0
		t.ok(played and k.fighter(1 - who).health < 1000, "his Ultimate landed, player %d" % who)
		t.equal([k.state.phase, _offers(k)], [Rounds.FIGHT, 0],
				"the Ultimate alone did not take it, player %d" % who)
		k.fighter(1 - who).health = 1
		k.place(who, -6000 if who == 0 else 6000, 0)
		k.place(1 - who, 6000 if who == 0 else -6000, 0)
		_press(k, who, InputWord.HORIZONTAL)
		_closes(t, k, who, "by the blow after his Ultimate, player %d" % who)


# So that it is not only his missing scene that refuses the offer.
func _with_a_scene(t: Check) -> void:
	for who: int in 2:
		var k := _match_point(who)
		_forced(k, who)
		_press(k, who, InputWord.HORIZONTAL)
		for i: int in 60:
			k.hold(0)
		t.equal([k.state.phase, _offers(k)], [Rounds.FINISH, 1],
				"with a scene a blow is offered on, player %d" % who)
		k = _match_point(who)
		_forced(k, who)
		_press(k, who, InputWord.ULTIMATE)
		_closes(t, k, who, "by the Ultimate of one with a scene, player %d" % who)
		t.equal(k.fighter(1 - who).action, "lie", "and the struck one stays down, %d" % who)


static func _forced(k: Kit, who: int) -> void:
	k.rules = k.rules.duplicate(true)
	k.rules.fighters[who].final_ticks = 300


# Itsuki's last blow and Shihou's Ultimate landing on the same tick.
func _traded(t: Check) -> void:
	for winner: int in 2:
		var k := _match_point(1 - winner)
		# _match_point leaves Itsuki all but dead; here it is Shihou who is.
		k.fighter(winner).health = int(Kit.new().fighter(0).health)
		k.fighter(winner).energy = 0
		k.fighter(1 - winner).health = 1
		var moves: Array = [k.rules.fighters[k.fighter(0).who].moves,
				k.rules.fighters[k.fighter(1).who].moves]
		var lead: int = int(moves[1 - winner][MOUNTAIN].start) \
				- int(moves[winner]["Straight Cut"].start)
		Attacks.begin(k.fighter(1 - winner), k.fighter(winner), MOUNTAIN, true)
		k.hold(0, 0, lead)
		Attacks.begin(k.fighter(winner), k.fighter(1 - winner), "Straight Cut", true)
		var down: bool = false
		var offered: bool = false
		for i: int in 900:
			var playing: bool = int(k.state.scene_left) > 0
			k.hold(0)
			offered = offered or k.state.phase == Rounds.FINISH
			if playing and int(k.state.scene_left) == 0:
				down = k.fighter(winner).action == "lie"
		t.ok(k.fighter(1 - winner).health == 0 and down,
				"both landed and the scene laid him down, winner %d" % winner)
		t.equal([offered, _offers(k), k.state.phase, k.state.wins[winner]],
				[false, 0, Rounds.OVER, int(k.rules.combat.rounds_to_win)],
				"no offer and the match is Itsuki's, %d" % winner)


static func _match_point(who: int) -> Kit:
	var names: Array[String] = ["itsuki", "itsuki"]
	names[who] = "shihou"
	var k := Kit.new(names)
	k.reset()
	var short: int = int(k.rules.combat.rounds_to_win) - 1
	k.state.wins = [short, short]
	k.place(0, -6000, 0)
	k.place(1, 6000, 0)
	k.fighter(who).energy = int(k.rules.combat.energy_segments) * int(k.rules.combat.energy_segment)
	k.fighter(1 - who).health = 1
	return k


static func _press(k: Kit, who: int, word: int) -> void:
	k.hold(word if who == 0 else 0, word if who == 1 else 0)


static func _offers(k: Kit) -> int:
	return k.events.filter(func(e: Dictionary) -> bool: return e.kind == "final_offer").size()


func _closes(t: Check, k: Kit, who: int, what: String) -> void:
	var offered: bool = false
	for i: int in 900:
		k.hold(0)
		offered = offered or k.state.phase == Rounds.FINISH
	t.equal([offered, _offers(k), k.state.phase, k.state.wins[who]],
			[false, 0, Rounds.OVER, int(k.rules.combat.rounds_to_win)],
			"no offer and the match closes, " + what)
