# Getting up goes from one pose to another: from the floor into the roll's end or
# the rise, and from the rise to guard. No hand or foot is put somewhere else in
# one tick there. With the private art only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const InputWord := preload("res://sim/input_word.gd")

const WATCHED: Array[String] = ["LeftHand", "RightHand", "LeftFoot", "RightFoot"]
## The furthest one goes in the tick of a change, in meters. Unjoined, 0.48.
const MOST: float = 0.17


func run(t: Check) -> void:
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		t.skip("art", "no private art, nothing to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for names: Array in [["shihou", "itsuki"], ["itsuki", "shihou"]]:
		var shihou: bool = names[0] == "shihou"
		for blow: String in ["Skyhook" if shihou else "Rising Moon", "Baseball Slide" if shihou else "Slide"]:
			for roll: bool in [false, true]:
				await _get_up(t, names, blow, roll)
	MatchView.models = models


func _get_up(t: Check, names: Array, blow: String, roll: bool) -> void:
	var s: RefCounted = Lie.new()
	await s._open(names, 1.3)
	var game: Node = s._game
	var fighters: Array = game.session.state.fighters
	Attacks.begin(fighters[0], fighters[1], blow, true)
	var last: Array[Vector3] = []
	var was: String = ""
	var most: float = 0.0
	var changes: int = 0
	var rolled: bool = false
	for i: int in 320:
		var me: Dictionary = game.session.state.fighters[1]
		s._words[1] = InputWord.UP if roll and me.action == Reactions.LIE \
				and int(me.action_tick) >= 20 else 0
		await s._tick()
		me = game.session.state.fighters[1]
		var skeleton: Skeleton3D = game.view.model(1).get("skeleton")
		var now: Array[Vector3] = []
		for bone: String in WATCHED:
			now.append(skeleton.global_transform
					* skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
		var action: String = me.action
		rolled = rolled or action == Reactions.ROLL
		if action != was and (action == Reactions.RISE and was in [Reactions.LIE, Reactions.ROLL]
				or action == "idle" and was == Reactions.RISE):
			changes += 1
			for k: int in now.size():
				most = maxf(most, now[k].distance_to(last[k]))
		was = action
		last = now
		if changes == 2:
			break
	t.ok(rolled == roll and changes == 2 and most <= MOST, "%s after %s%s: %.3f m at most where the pose changes"
			% [names[1], blow, ", rolled" if roll else "", most])
	await s._close()
