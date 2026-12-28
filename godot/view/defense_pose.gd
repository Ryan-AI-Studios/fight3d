# The poses of throws and Deflect, in the shape attack_pose.gd describes. A
# reach for a throw shows an open hand held out and the sword held back, which
# no attack does. A Deflect that is up and one that has missed look unlike each
# other and unlike a guard.
extends RefCounted


## A throw or Deflect action over the guard pose. Others are left as they are.
static func shape(pose: Dictionary, action: String, time: float, rules: Dictionary,
		height: float) -> void:
	var combat: Dictionary = rules.combat
	match action:
		"throw":
			_reach(pose, height, clampf(time / (float(combat.throw_start) * 0.6), 0.0, 1.0))
		"holding":
			_reach(pose, height, 1.0)
		"held":
			pose.lean = -0.3
			pose.hand = Vector3(0.1, height * 0.42, 0.5)
			pose.blade = Vector3(0.2, -0.8, 0.5)
		"toss":
			_reach(pose, height, 1.0)
			pose.yaw = 0.8
			pose.off_hand = Vector3(0.2, height * 0.55, -0.65)
		"broke":
			pose.lean = -0.3
			pose.legs = [Vector2(0.5, -0.5), Vector2(-0.45, -0.3)]
		"deflect":
			if time <= float(combat.deflect_last) + 0.5:
				up(pose, height)
			else:
				_missed(pose, height)


## The blade held high and slanted, ready to turn a strike aside.
static func up(pose: Dictionary, height: float) -> void:
	pose.lean = 0.02
	pose.hand = Vector3(0.45, height * 0.72, 0.3)
	pose.blade = Vector3(0.15, 0.45, -0.9)


# Caught nothing: the sword has dropped past and the body follows it.
static func _missed(pose: Dictionary, height: float) -> void:
	pose.lean = 0.35
	pose.hand = Vector3(0.5, height * 0.38, -0.25)
	pose.blade = Vector3(0.45, -0.75, -0.5)


static func _reach(pose: Dictionary, height: float, part: float) -> void:
	pose.lean = lerpf(float(pose.get("lean", 0.0)), 0.35, part)
	pose.hand = (pose.hand as Vector3).lerp(Vector3(-0.1, height * 0.45, 0.35), part)
	pose.blade = (pose.blade as Vector3).lerp(Vector3(-0.8, -0.3, 0.5), part)
	pose.off_hand = (pose.hand as Vector3).lerp(Vector3(0.78, height * 0.74, -0.12), part)
	pose.balance = part
