# The pose of everything that is not an attack. See attack_pose.gd for the shape
# of a pose. tip tilts the whole body back, lift raises it off its back and spin
# turns it about its own length.
extends RefCounted

const AttackPose := preload("res://view/attack_pose.gd")
const DefensePose := preload("res://view/defense_pose.gd")


## time is the action tick with the fraction between ticks.
static func of(action: String, time: float, rules: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = AttackPose.guard(height)
	pose.tip = 0.0
	pose.lift = 0.0
	pose.spin = 0.0
	match action:
		"guard", "blockstun":
			_block(pose, height)
			if action == "blockstun":
				pose.lean = -0.12
		"duck":
			_block(pose, height)
			_crouch(pose, height, float(rules.movement.duck_height) / 10000.0)
		"takeoff", "land":
			# Sinking takes a few ticks and not one.
			var down: float = clampf(time / 3.0, 0.0, 1.0)
			pose.legs = [Vector2(0.7, -1.3) * down, Vector2(0.6, -1.2) * down]
			pose.hip = height * lerpf(0.45, 0.37, down)
			pose.lean = lerpf(0.08, 0.25, down)
		"air":
			var rise: float = sin(PI * clampf(time / float(rules.movement.air_ticks + 1), 0.0, 1.0))
			pose.legs = [Vector2(1.3 * rise, -1.9 * rise), Vector2(0.6 * rise, -1.4 * rise)]
		"stagger":
			pose.lean = -0.35
			# The sword stays out in front, where it is seen.
			pose.hand = Vector3(0.3, height * 0.62, 0.36)
			pose.blade = Vector3(0.75, -0.45, 0.45)
			pose.legs = [Vector2(0.5, -0.5), Vector2(-0.45, -0.3)]
		"launched":
			_limp(pose, height)
			pose.tip = 1.1
			pose.lift = 0.5
		"fall":
			_limp(pose, height)
			var part: float = clampf(time / float(rules.combat.fall_ticks), 0.0, 1.0)
			pose.tip = PI * 0.5 * part
			pose.lift = 0.15 * part
		"lie":
			_limp(pose, height)
			pose.tip = PI * 0.5
			pose.lift = 0.15
		"roll":
			_limp(pose, height)
			var turned: float = clampf(time / float(rules.combat.roll_ticks), 0.0, 1.0)
			# Arms in and legs straight, rolling over along the ground.
			pose.lean = 0.0
			pose.legs = [Vector2(0.1, -0.2), Vector2(0.0, -0.05)]
			pose.hand = Vector3(0.17, height * 0.55, 0.0)
			pose.blade = Vector3(0.0, -1.0, 0.0)
			pose.tip = PI * 0.5
			# Over its shoulders a body rides higher than on its back.
			pose.lift = 0.15 + 0.11 * minf(sin(PI * turned) * 2.0, 1.0)
			pose.spin = TAU * turned
		"rise", "spring":
			var length: int = rules.combat.spring_ticks if action == "spring" else rules.combat.rise_ticks
			var up: float = clampf(time / float(length), 0.0, 1.0)
			pose.tip = PI * 0.5 * (1.0 - up)
			pose.lift = 0.15 * (1.0 - up)
			# The legs fold to the hip's height, so the feet stay under it.
			pose.hip = height * lerpf(0.25, 0.45, up)
			_fold(pose, height)
		_:
			DefensePose.shape(pose, action, time, rules, height)
	return pose


# The sword upright across the body.
static func _block(pose: Dictionary, height: float) -> void:
	pose.hand = Vector3(0.42, height * 0.5, -0.12)
	pose.blade = Vector3(0.1, 1.0, 0.25)


static func _crouch(pose: Dictionary, height: float, tall: float) -> void:
	pose.lean = 0.6
	var leg: float = height * 0.47
	pose.hip = maxf(tall - (height - leg) * cos(0.6), leg * 0.25)
	_fold(pose, height)
	pose.hand.y = float(pose.hip) + height * 0.15


static func _fold(pose: Dictionary, height: float) -> void:
	var bend: float = acos(clampf(float(pose.hip) / (height * 0.47), 0.0, 1.0))
	pose.legs = [Vector2(bend, -2.0 * bend), Vector2(bend, -2.0 * bend)]


static func _limp(pose: Dictionary, height: float) -> void:
	pose.hand = Vector3(0.2, height * 0.55, 0.5)
	pose.blade = Vector3(0.3, -0.5, 0.8)
	pose.hip = height * 0.47
	pose.legs = [Vector2(0.35, -0.5), Vector2(0.05, -0.2)]
