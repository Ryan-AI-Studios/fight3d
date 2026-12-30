# The staff fighter's planned arms, on the finished model: every strike made with
# the staff has rows worked out from the move as it is, the blow's draw after a
# reset is the one played through to it, and both hands stay on the staff.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const MatchView := preload("res://view/match_view.gd")
const Units := preload("res://view/units.gd")
const ArmPlan := preload("res://view/monkey/arm_plan.gd")

## Meters a hand's socket may lie from the staff's line, and an elbow or a hand
## from where it was, between the two draws of the blow.
const OFF: float = 0.015
const SAME: float = 0.001
const BONES: Array[String] = ["LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"]


static func run(t: Check) -> void:
	var names: Array[String] = ["shihou", "itsuki"]
	var strike := Strike.new(names)
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	var model: Node3D = view.model(0)
	var height: float = float(strike.k.rules.fighters[0].height) / Units.METER
	var stale: Array[String] = []
	var differs: Array[String] = []
	var off: Array[String] = []
	for name: String in ArmPlan.TURNS:
		var move: Dictionary = strike.k.rules.fighters[0].moves[name]
		if ArmPlan.key(name, move, height) != ArmPlan.TURNS[name][0]:
			stale.append(name)
			continue
		var states: Array = _states(strike, name)
		var far: float = 0.0
		var whole: Array = []
		model.reset()
		view.draw_between(states[0], states[0], 1.0)
		for i: int in range(1, states.size()):
			view.draw_between(states[i - 1], states[i], 1.0)
			# A hand let go of the staff is posed as it goes, plan or none.
			if model.retarget.get("_planned"):
				far = maxf(far, _off(model))
		whole = _bones(model)
		model.reset()
		view.draw_between(states[-2], states[-1], 1.0)
		var cold: Array = _bones(model)
		for b: int in BONES.size():
			if (cold[b] as Vector3).distance_to(whole[b]) > SAME:
				differs.append("%s %s" % [name, BONES[b]])
		if far > OFF:
			off.append("%s %.1f cm" % [name, far * 100.0])
	t.ok(not ArmPlan.TURNS.is_empty() and stale.is_empty(),
			"arm plan: every planned strike was worked out from the move as it is, not: %s" % ", ".join(stale))
	t.ok(differs.is_empty(), "arm plan: the blow is drawn the same after a reset: %s" % ", ".join(differs))
	t.ok(off.is_empty(), "arm plan: both hands stay on the staff: %s" % ", ".join(off))
	view.queue_free()


# From the move's first tick to the first one the blow holds.
static func _states(strike: Strike, name: String) -> Array:
	if strike.moves.has(name):
		strike.begin(name, 16000)
	else:
		strike.k.reset()
		strike.apart(16000)
		strike.k.state.fighters[0].energy = 300
		Attacks.begin(strike.k.fighter(0), strike.k.fighter(1), name, true)
	var states: Array = [strike.k.state.duplicate(true)]
	for tick: int in int(strike.k.rules.fighters[0].moves[name].total):
		if int(strike.k.state.freeze) > 0:
			break
		strike.k.hold(0, 0)
		states.append(strike.k.state.duplicate(true))
	return states


static func _bones(model: Node3D) -> Array:
	return BONES.map(func(bone: String) -> Vector3: return model.retarget.rig.at(bone))


# The further hand's socket from the staff's line, in meters.
static func _off(model: Node3D) -> float:
	var staff: Transform3D = model.retarget.staff
	var line: Vector3 = staff.basis.y.normalized()
	var far: float = 0.0
	for socket: String in ["WeaponL", "WeaponR"]:
		var from: Vector3 = (model.retarget.rig.at(socket) as Vector3) - staff.origin
		far = maxf(far, (from - line * from.dot(line)).length())
	return far
