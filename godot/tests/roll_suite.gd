# Rolling along the floor: he turns over without his head or a limb jumping, on
# the floor and neither in it nor above it. With the private art only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const InputWord := preload("res://sim/input_word.gd")

## The furthest each goes in a tick against the model, in meters.
const MOST: Dictionary = {"Head": 0.25, "Hips": 0.2, "LeftHand": 0.4, "RightHand": 0.4,
		"LeftFoot": 0.3, "RightFoot": 0.3}
## The furthest his right hand goes in a tenth of a tick, in meters: a hand that
## jumps between two pictures can still be within MOST over the whole tick.
const TENTH: float = 0.14
## No joint of these is lower than this above the floor.
const LOW: float = 0.02
## His shoulders, back or hips are this near the floor at every tick, or he
## hovers: a hand or a heel on it carries nobody.
const NEAR: float = 0.03
const CARRIES: Array[String] = ["back", "hips", "thigh L", "thigh R"]
## Or a shoulder joint this low: the upper arm reaching down to the floor from a
## trunk in the air carries nobody either.
const SHOULDER: float = 0.13
## Both ends of the trunk stay this near it: one of them in the air for this many
## ticks together reads as a roll off the floor, though the other or a limb is down.
const TRUNK: float = 0.06
const HANGS: int = 3
## Nor is any of him but what hangs loose sunk deeper than this.
const SUNK: float = -0.06
## Cloth, hair and what he carries may hang or lie anywhere.
const LOOSE: Array[String] = ["weapon", "other", "hair"]


func run(t: Check) -> void:
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		t.skip("art", "no private art, nothing to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for names: Array in [["shihou", "itsuki"], ["itsuki", "shihou"]]:
		await _roll(t, names, "Skyhook" if names[0] == "shihou" else "Rising Moon")
	MatchView.models = models


func _roll(t: Check, names: Array, blow: String) -> void:
	var s: RefCounted = Lie.new()
	await s._open(names, 1.3)
	var game: Node = s._game
	var fighters: Array = game.session.state.fighters
	Attacks.begin(fighters[0], fighters[1], blow, true)
	var last: Dictionary = {}
	var ticks: int = 0
	var jumps: Array[String] = []
	var snaps: Array[String] = []
	var drawn := Vector3.INF
	var furthest: float = 0.0
	var under: Array[String] = []
	var off: Array[String] = []
	var hung: Array[String] = []
	var up: Dictionary = {"hips": 0, "chest": 0}
	for i: int in 320:
		var me: Dictionary = game.session.state.fighters[1]
		s._words[1] = InputWord.UP if me.action == Reactions.LIE and int(me.action_tick) >= 20 else 0
		var older: Dictionary = game.session.state.duplicate(true)
		await s._tick()
		me = game.session.state.fighters[1]
		if me.action == Reactions.LIE:
			# The first tenth of the roll is taken from where he lay.
			var lain: Skeleton3D = game.view.model(1).get("skeleton")
			drawn = lain.global_transform * lain.get_bone_global_pose(lain.find_bone("RightHand")).origin
		elif me.action == Reactions.ROLL:
			for tenth: int in range(1, 11):
				game.view.draw_between(older, game.session.state, tenth / 10.0)
				var rig: Skeleton3D = game.view.model(1).get("skeleton")
				var hand: Vector3 = rig.global_transform * rig.get_bone_global_pose(
						rig.find_bone("RightHand")).origin
				if drawn != Vector3.INF:
					furthest = maxf(furthest, hand.distance_to(drawn))
					if hand.distance_to(drawn) > TENTH and snaps.size() < 6:
						snaps.append("%.2f at %.1f" % [hand.distance_to(drawn),
								int(me.action_tick) - 1 + tenth / 10.0])
				drawn = hand
		var model: Node3D = game.view.model(1)
		var skeleton: Skeleton3D = model.get("skeleton")
		var now: Dictionary = {}
		for bone: String in MOST:
			now[bone] = model.to_local(skeleton.global_transform
					* skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
		if me.action == Reactions.ROLL:
			ticks += 1
			var low: Dictionary = Lie._lowest(model)
			var least: float = INF
			for part: String in CARRIES:
				least = minf(least, low.get(part, INF))
			for side: String in ["Left", "Right"]:
				var joint: int = skeleton.find_bone(side + "UpperArm")
				least = minf(least, (skeleton.global_transform
						* skeleton.get_bone_global_pose(joint).origin).y - SHOULDER + NEAR)
			if least > NEAR:
				off.append("%.3f at %d" % [least, me.action_tick])
			for part: String in up:
				up[part] = int(up[part]) + 1 if low.get(part, INF) > TRUNK else 0
				if up[part] >= HANGS:
					hung.append("%s %.3f at %d" % [part, low.get(part, INF), me.action_tick])
			for part: String in low:
				if part not in LOOSE and low[part] < SUNK:
					under.append("%s at %d, %.3f" % [part, me.action_tick, low[part]])
			for bone: String in MOST:
				var went: float = (now[bone] as Vector3).distance_to(last[bone])
				if went > MOST[bone]:
					jumps.append("%s %.2f at %d" % [bone, went, me.action_tick])
				if (now[bone] as Vector3).y + model.position.y < LOW:
					under.append("%s at %d, %.3f" % [bone, me.action_tick, (now[bone] as Vector3).y + model.position.y])
		elif ticks > 0:
			break
		last = now
	t.ok(ticks >= 14, "%s: rolled for %d ticks" % [names[1], ticks])
	t.ok(jumps.is_empty(), "%s: nothing jumps, but %s" % [names[1], jumps])
	t.ok(snaps.is_empty(), "%s: the right hand does not snap, but %s (furthest %.3f)"
			% [names[1], snaps, furthest])
	t.ok(under.is_empty(), "%s: no joint in the floor, but %s" % [names[1], under])
	t.ok(off.is_empty(), "%s: he rolls on the floor, but %s" % [names[1], off])
	t.ok(hung.is_empty(), "%s: hips and chest stay down, but %s" % [names[1], hung])
	await s._close()
