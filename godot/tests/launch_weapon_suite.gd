# The weapon stays in the hand of a launched fighter from the blow until he
# stands again: in the air, at the touchdown, and rolling or rising early. His
# fist may hold the staff anywhere between its ends, but it passes through the
# fist evenly, and no part of him jumps as he gets up.
# With the private art only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const InputWord := preload("res://sim/input_word.gd")
const MonkeyStaff := preload("res://view/monkey/monkey_staff.gd")

## The palm's point is this far at most from the sword's grip, or from the
## staff's shaft.
const HELD: float = 0.08
## The most of the staff that passes through his fist in a tick, and the furthest
## a joint moves in a tick of getting up; meters.
const SLID: float = 0.2
const RISING: float = 0.32
## In the first ticks of rising he is still taking the staff up to its end.
const TAKES_UP: int = 3


func run(t: Check) -> void:
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		t.skip("art", "no art with a lying pose to measure")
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
	# Where along the staff the fist was, and where his joints were.
	var gripped: float = INF
	var slid: float = 0.0
	var slid_when: String = ""
	var joints: Array[Vector3] = []
	var jumped: float = 0.0
	var jumped_when: String = ""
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
		var now: String = "%s %d" % [his.action, his.action_tick]
		if model.staff != null:
			var along: Vector3 = weapon.transform.basis.y.normalized()
			var from: Vector3 = hand.origin - weapon.transform.origin
			var on: float = from.dot(along)
			var half: float = MonkeyStaff.half(0.0)
			gap = (from - along * clampf(on, -half, half)).length()
			var taking: bool = his.action == Reactions.RISE and int(his.action_tick) <= TAKES_UP
			if gripped != INF and not taking and absf(on - gripped) > slid:
				slid = absf(on - gripped)
				slid_when = now
			gripped = on
		var last: Array[Vector3] = joints
		joints = Lie._joints(model)
		if his.action == Reactions.RISE:
			for k: int in last.size():
				if joints[k].distance_to(last[k]) > jumped:
					jumped = joints[k].distance_to(last[k])
					jumped_when = "%s %s" % [Lie.WATCHED[k], now]
		if gap > furthest:
			furthest = gap
			when = now
	t.ok(seen.has(Reactions.RISE) and (word != InputWord.UP or seen.has(Reactions.ROLL)),
			"%s %s: launched, down and up again" % [who[1], leaves])
	t.ok(furthest < HELD, "%s %s: the weapon is %.2f m from his hand at most (%s)"
			% [who[1], leaves, furthest, when])
	if who[1] == "shihou":
		t.ok(slid < SLID, "%s %s: the staff slides %.2f m through his fist in a tick at most (%s)"
				% [who[1], leaves, slid, slid_when])
		t.ok(jumped <= RISING, "%s %s: no jump getting up: %.3f (%s)"
				% [who[1], leaves, jumped, jumped_when])
	s._front.queue_free()
