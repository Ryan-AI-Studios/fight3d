# The weapon stays in the hand of a launched fighter from the blow until he
# stands again: in the air, at the touchdown, and rolling or rising early.
# With the private art only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const InputWord := preload("res://sim/input_word.gd")

## The staff's grip is this far from the palm's point; the sword's is at it.
const HELD: float = 0.08


func run(t: Check) -> void:
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		t.ok(true, "no art with a lying pose to measure")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for who: Array in [["shihou", "itsuki"], ["itsuki", "shihou"]]:
		for leaves: Array in [["lies", 0], ["rolls early", InputWord.UP],
				["rises early", InputWord.GUARD]]:
			await _launch(t, who, leaves[0], leaves[1])
	MatchView.models = models


# word is what he holds once he lies.
func _launch(t: Check, who: Array, leaves: String, word: int) -> void:
	var s: RefCounted = Lie.new()
	await s._open(who, 1.2)
	var game: Node = s._game
	Attacks.begin(game.session.state.fighters[0], game.session.state.fighters[1],
			"Skyhook" if who[0] == "shihou" else "Rising Moon", true)
	var furthest: float = 0.0
	var when: String = ""
	var seen: Dictionary = {}
	for i: int in 250:
		var his: Dictionary = game.session.state.fighters[1]
		s._words[1] = word if his.action == Reactions.LIE and int(his.action_tick) >= 2 else 0
		await s._tick()
		his = game.session.state.fighters[1]
		if not Reactions.is_down(his.action) and his.action != Reactions.LAUNCHED:
			if seen.has(Reactions.LAUNCHED):
				break
			continue
		seen[his.action] = true
		var model: Node3D = game.view.model(1)
		var weapon: Node3D = model.staff if model.staff != null else model.weapon
		var rig: RefCounted = model.retarget.rig
		var hand := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
		var gap: float = (hand.affine_inverse() * weapon.transform.origin).length()
		if gap > furthest:
			furthest = gap
			when = "%s %d" % [his.action, his.action_tick]
	t.ok(seen.has(Reactions.RISE) and (word != InputWord.UP or seen.has(Reactions.ROLL)),
			"%s %s: launched, down and up again" % [who[1], leaves])
	t.ok(furthest < HELD, "%s %s: the weapon is %.2f m from his hand at most (%s)"
			% [who[1], leaves, furthest, when])
	s._front.queue_free()
