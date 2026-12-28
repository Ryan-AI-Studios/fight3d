# Two blows on one tick at match point: the Final Stroke is offered only to a
# winner whose own blow was a grounded one and who is left standing.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/final_kit.gd")
const Rounds := preload("res://sim/rounds.gd")
const Attacks := preload("res://sim/attacks.gd")
const Results := preload("res://sim/results.gd")
const FinalStroke := preload("res://sim/final_stroke.gd")


func run(t: Check) -> void:
	_traded_for_a_scene(t)
	_traded_blows(t)


# The winning blow and the loser's Ultimate land on the same tick: the Ultimate's
# scene is played, and the match then closes with no offer.
func _traded_for_a_scene(t: Check) -> void:
	for winner: int in 2:
		var kit := Kit.new()
		kit.setup(winner)
		var mine: Dictionary = kit.state.fighters[winner]
		var theirs: Dictionary = kit.state.fighters[1 - winner]
		Attacks.begin(mine, theirs, "Straight Cut", true)
		kit.tick()
		Attacks.begin(kit.state.fighters[1 - winner], kit.state.fighters[winner], "Eye of the Storm", true)
		for i: int in 40:
			kit.tick()
			if int(kit.state.scene_left) > 0:
				break
		t.ok(int(kit.state.scene_left) > 0 and kit.state.fighters[1 - winner].health == 0
				and kit.state.fighters[winner].health > 0, "both landed, winner %d" % winner)
		var offered: bool = kit.state.phase == Rounds.FINISH
		for i: int in 500:
			kit.tick()
			offered = offered or kit.state.phase == Rounds.FINISH
		t.ok(not offered and kit.kinds("final_offer") == 0,
				"no offer, then or after the scene, winner %d" % winner)
		t.equal([kit.state.phase, kit.state.wins[winner]], [Rounds.OVER, 3], "the match closes")


# Both strike on the same tick, the one who is to win having the last say: by
# either player, so their blow is told before the other's and after it.
func _traded_blows(t: Check) -> void:
	for winner: int in 2:
		# In the air as the blows meet: not a grounded strike, whatever the other
		# blow makes of the jumper first.
		var kit: Kit = _trade(winner, "Straight Cut", "air")
		t.equal(kit.state.fighters[winner].felled, 0, "a jumping blow in a trade, %d" % winner)
		kit = _trade(winner, "Rising Moon", "attack")
		t.equal([kit.state.fighters[winner].felled, FinalStroke.due(kit.state, kit.rules, winner)],
				[1, false], "the winner launched by the same trade, %d" % winner)
		kit = _trade(winner, "Turning Tide", "attack")
		t.ok(not FinalStroke.due(kit.state, kit.rules, winner), "or knocked down, %d" % winner)
		kit = _trade(winner, "Straight Cut", "attack")
		t.ok(FinalStroke.due(kit.state, kit.rules, winner), "only staggered, still offered, %d" % winner)


static func _trade(winner: int, theirs: String, action: String) -> Kit:
	var kit := Kit.new()
	kit.setup(winner)
	kit.state.fighters[winner].action = action
	var contacts: Array = []
	for attacker: int in 2:
		var name: String = "Straight Cut" if attacker == winner else theirs
		contacts.append({"attacker": attacker, "move": kit.rules.fighters[0].moves[name],
				"blocked": false, "deflected": false, "counter": false})
	Results.apply(kit.state, kit.rules, contacts, 1, [])
	return kit
