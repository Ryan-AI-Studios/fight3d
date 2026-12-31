# The staff fighter's planned arms, on the finished model: every strike made with
# the staff has rows worked out from the move as it is, the blow's draw after a
# reset is the one played through to it, both hands stay on the staff, and no arm
# bone goes out and straight back in a tick.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const MatchView := preload("res://view/match_view.gd")
const Units := preload("res://view/units.gd")
const MonkeyStrike := preload("res://view/monkey/monkey_strike.gd")
const ArmPlan := preload("res://view/monkey/arm_plan.gd")

## Meters a hand's socket may lie from the staff's line, and an elbow or a hand
## from where it was, between the two draws of the blow.
const OFF: float = 0.015
const SAME: float = 0.001
## A bone goes out and back when it turns this far both ways in a tick each, in
## radians, and ends much nearer where it was.
const SPIKE: float = PI / 9.0
const BETWEEN: float = 0.6
## Left as they are, just before a blow: move, bone and attack tick. The arm is
## folded nearly flat on the staff, or the hand is still turning into the hit; the
## game without the plan turns about as far or further there.
const HELD_BY: Array[String] = ["Mountain Fall RightUpperArm 29", "Mountain Fall RightLowerArm 29",
		"Tail Feint LeftLowerArm 25"]
const ARM: Array[String] = ["LeftUpperArm", "LeftLowerArm", "LeftHand",
		"RightUpperArm", "RightLowerArm", "RightHand"]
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
	var unfollowed: Array[String] = []
	var unfrozen: Array[String] = []
	var spikes: Array[String] = []
	var unplanned: Array[String] = []
	var moves: Dictionary = strike.k.rules.fighters[0].moves
	for name: String in moves:
		var move: Dictionary = moves[name]
		# The close strikes hold the staff short and have no turns to plan.
		if move.kind in ["horizontal", "vertical"] and not move.has("cast") and not move.has("close") \
				and int(move.get("scene", 0)) == 0 and MonkeyStrike.by(move) == "staff" \
				and not ArmPlan.TURNS.has(name):
			unplanned.append(name)
	for name: String in ArmPlan.TURNS:
		var move: Dictionary = moves[name]
		if ArmPlan.key(name, move, height) != ArmPlan.TURNS[name][0]:
			stale.append(name)
			continue
		var states: Array = _states(strike, name)
		if states.size() < 2 or int(states[-1].freeze) == 0:
			unfrozen.append(name)
			continue
		var followed: bool = false
		var far: float = 0.0
		var whole: Array = []
		model.reset()
		view.draw_between(states[0], states[0], 1.0)
		for i: int in range(1, states.size()):
			view.draw_between(states[i - 1], states[i], 1.0)
			# A hand let go of the staff is posed as it goes, plan or none.
			if model.retarget.get("_planned"):
				followed = true
				far = maxf(far, _off(model))
		whole = _bones(model)
		model.reset()
		view.draw_between(states[-2], states[-1], 1.0)
		var cold: Array = _bones(model)
		for b: int in BONES.size():
			if (cold[b] as Vector3).distance_to(whole[b]) > SAME:
				differs.append("%s %s" % [name, BONES[b]])
		if not followed:
			unfollowed.append(name)
		spikes.append_array(_spikes(strike, view, name))
		if far > OFF:
			off.append("%s %.1f cm" % [name, far * 100.0])
	t.ok(not ArmPlan.TURNS.is_empty() and stale.is_empty(),
			"arm plan: every planned strike was worked out from the move as it is, not: %s" % ", ".join(stale))
	t.ok(differs.is_empty(), "arm plan: the blow is drawn the same after a reset: %s" % ", ".join(differs))
	t.ok(off.is_empty(), "arm plan: both hands stay on the staff: %s" % ", ".join(off))
	t.ok(unplanned.is_empty(), "arm plan: every strike made with the staff has one, not: %s" % ", ".join(unplanned))
	t.ok(unfrozen.is_empty(), "arm plan: each strike's blow was looked at, not: %s" % ", ".join(unfrozen))
	t.ok(unfollowed.is_empty(), "arm plan: each plan was followed, not: %s" % ", ".join(unfollowed))
	t.ok(spikes.is_empty(), "arm plan: no arm bone goes out and back in a tick: %s" % ", ".join(spikes))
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


# The bones that go out and straight back over the whole move as it is played.
static func _spikes(strike: Strike, view: MatchView, name: String) -> Array[String]:
	var model: Node3D = view.model(0)
	_states(strike, name)
	strike.k.reset()
	if strike.moves.has(name):
		strike.begin(name, 16000)
	else:
		strike.apart(16000)
		strike.k.state.fighters[0].energy = 300
		Attacks.begin(strike.k.fighter(0), strike.k.fighter(1), name, true)
	model.reset()
	view.draw_between(strike.k.state, strike.k.state, 1.0)
	var drawn: Array = []
	var ticks: Array[int] = []
	for tick: int in int(strike.k.rules.fighters[0].moves[name].total) + 120:
		var older: Dictionary = strike.k.state.duplicate(true)
		strike.k.hold(0, 0)
		view.draw_between(older, strike.k.state, 1.0)
		var fighter: Dictionary = strike.k.fighter(0)
		if fighter.attack != name:
			break
		if int(strike.k.state.freeze) == 0 and model.retarget.get("_planned") \
				and (ticks.is_empty() or int(fighter.attack_tick) > ticks[-1]):
			ticks.append(int(fighter.attack_tick))
			drawn.append(ARM.map(func(bone: String) -> Quaternion:
				return model.retarget.rig.turned(bone).get_rotation_quaternion()))
	var found: Array[String] = []
	for i: int in range(1, drawn.size() - 1):
		if ticks[i + 1] - ticks[i - 1] != 2:
			continue
		for b: int in ARM.size():
			var before: float = (drawn[i - 1][b] as Quaternion).angle_to(drawn[i][b])
			var after: float = (drawn[i][b] as Quaternion).angle_to(drawn[i + 1][b])
			var across: float = (drawn[i - 1][b] as Quaternion).angle_to(drawn[i + 1][b])
			if minf(before, after) > SPIKE and across < maxf(before, after) * BETWEEN \
					and not HELD_BY.has("%s %s %d" % [name, ARM[b], ticks[i]]):
				found.append("%s %s %d (%.0f/%.0f)" % [name, ARM[b], ticks[i], rad_to_deg(before),
						rad_to_deg(after)])
	return found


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
