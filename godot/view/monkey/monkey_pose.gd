# The poses of the staff fighter that are not attacks: low, loose and never
# quite still. A pose names the staff by its middle and its direction, the palm
# of each hand by how far along it from the middle, and the tail by the three
# numbers tail.gd reads. See attack_pose.gd for the body's keys.
extends RefCounted

## Where along the staff the guard holds it.
const GRIP: float = -0.34
const BodyPose := preload("res://view/body_pose.gd")

## The staff's length in meters. It never changes.
const STAFF: float = 1.8
const HALF: float = STAFF * 0.5
## The figures below are for a fighter this tall.
const TALL: float = 1.55
## Which actions stand on the guard's own feet.
const STANDING: Array[String] = ["idle", "guard", "blockstun"]


## The ready stance. time is in ticks: the weight shifts and the tail moves.
static func guard(time: float) -> Dictionary:
	var breath: float = sin(time * 0.11)
	var shift: float = sin(time * 0.047)
	return {"mid": Vector3(0.3 + 0.02 * shift, 0.74 + 0.02 * breath, 0.05),
			"dir": Vector3(0.78, 0.45 + 0.04 * sin(time * 0.071), -0.42).normalized(),
			"grip": GRIP, "grip2": 0.12, "free": 0.0, "claw": Vector3(0.45, 0.8, -0.3),
			"hip": 0.6 + 0.02 * breath, "drive": 0.04 * shift, "sway": 0.02 * sin(time * 0.031),
			"lean": 0.3, "yaw": -0.25, "twist": 0.0, "look": 1.0, "recline": 0.0, "tilt": 0.03 * shift, "glance": 0.0,
			"tail": Vector3(-0.3, 0.6 * sin(time * 0.083), 1.7 + 0.35 * sin(time * 0.059)),
			"feet": [Vector3(0.3, 0.031, -0.24), Vector3(-0.3, 0.031, 0.24)]}


## A pose in the stand-in's words: the right palm and the staff from it.
static func shown(pose: Dictionary, height: float) -> Dictionary:
	var scale: float = height / TALL
	var out: Dictionary = pose.duplicate(true)
	var along: Vector3 = (pose.dir as Vector3).normalized()
	out.hand = (pose.mid as Vector3) * scale + along * float(pose.grip)
	out.blade = along
	out.length = HALF - float(pose.grip)
	out.balance = pose.free
	out.off_hand = (pose.claw as Vector3) * scale
	for key: String in ["hip", "drive", "sway"]:
		out[key] = float(pose.get(key, 0.0)) * scale
	if pose.has("feet"):
		out.feet = [(pose.feet[0] as Vector3) * scale, (pose.feet[1] as Vector3) * scale]
	for key: String in ["mid", "dir", "free", "claw"]:
		out.erase(key)
	return out


## Any action but an attack, over the body's own fall, roll and jump.
static func of(action: String, time: float, rules: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = BodyPose.of(action, time, rules, height)
	var own: Dictionary = guard(time)
	if not STANDING.has(action):
		own.erase("feet")
		for key: String in ["hip", "lean", "drive", "sway", "yaw", "tilt"]:
			own.erase(key)
	var shaped: Dictionary = _held(own, action, time, rules)
	var out: Dictionary = shown(shaped.merged({"hip": pose.hip * TALL / height}), height) \
			if not shaped.has("hip") else shown(shaped, height)
	if action == "duck":
		out.erase("hip")
		out.erase("lean")
	pose.merge(out, true)
	if action in ["rise", "spring"]:
		_stand(pose, action, time, rules, height)
	return pose


# Getting up ends as the guard stands, fist, staff, hips and feet: the drawn
# fighter's way up is blended into this.
static func _stand(pose: Dictionary, action: String, time: float, rules: Dictionary,
		height: float) -> void:
	var last: float = rules.combat.spring_ticks if action == "spring" else rules.combat.rise_ticks
	var share: float = smoothstep(last - 7.0, last - 5.0, time)
	if share <= 0.0:
		return
	var stood: Dictionary = shown(guard(time), height)
	for key: String in ["hand", "off_hand", "tail"]:
		pose[key] = (pose[key] as Vector3).lerp(stood[key], share)
	pose.blade = (pose.blade as Vector3).normalized().slerp(stood.blade, share)
	for key: String in ["grip", "grip2", "length", "balance", "hip", "lean", "drive", "sway",
			"yaw", "tilt"]:
		pose[key] = lerpf(pose.get(key, 0.0), stood[key], share)
	# The legs have the feet until now: stand_in.gd takes them over by footing.
	pose.feet = stood.feet
	pose.footing = share


# What the hands and tail do in each action.
static func _held(pose: Dictionary, action: String, time: float,
		rules: Dictionary) -> Dictionary:
	match action:
		"guard", "blockstun":
			# Upright before him, a hand near each end.
			pose.mid = Vector3(0.42, 0.78, 0.0)
			pose.dir = Vector3(0.1, 1.0, 0.2)
			pose.grip = -0.28
			pose.grip2 = 0.3
			pose.tail = Vector3(-0.5, 0.0, 1.2)
		"duck":
			pose.mid = Vector3(0.42, 0.55, 0.0)
			pose.dir = Vector3(0.1, 0.4, 1.0)
			pose.grip = 0.3
			pose.grip2 = -0.3
			pose.tail = Vector3(0.0, 0.8, 0.8)
		"takeoff", "land", "air":
			pose.mid = Vector3(0.3, 0.8, 0.05)
			pose.dir = Vector3(0.3, 0.2, -1.0)
			pose.grip = 0.3
			pose.grip2 = -0.3
			pose.tail = Vector3(0.3, 0.0, 1.0)
		"stagger":
			# The staff stays out in front, where it is seen.
			pose.mid = Vector3(0.55, 0.72, 0.45)
			pose.dir = Vector3(0.75, -0.42, 0.5)
			pose.grip = -0.2
			pose.free = 1.0
			pose.claw = Vector3(0.0, 1.2, -0.55)
			pose.tail = Vector3(0.5, 0.0, 1.2)
		"attack":
			# Under every attack, and alone once one is over: the hips stay down.
			pose.hip = 0.6
		"throw", "holding", "toss":
			# The staff held back in one hand, the other reaching to take hold.
			var part: float = 1.0
			if action == "throw":
				part = clampf(time / (float(rules.combat.throw_start) * 0.6), 0.0, 1.0)
			pose.mid = (pose.mid as Vector3).lerp(Vector3(-0.15, 0.75, 0.38), part)
			pose.dir = (pose.dir as Vector3).lerp(Vector3(-0.7, -0.15, 0.6), part)
			pose.grip = lerpf(pose.grip, 0.1, part)
			pose.claw = Vector3(0.45, 0.8, -0.3).lerp(Vector3(0.75, 1.12, -0.12), part)
			pose.free = part
			pose.tail = Vector3(0.2, 0.0, 1.3)
		"held":
			# Pulled in by the collar, the staff still in one hand.
			pose.mid = Vector3(0.0, 0.7, 0.42)
			pose.dir = Vector3(-0.3, -0.2, 0.9)
			pose.grip = -0.1
			pose.free = 1.0
			pose.claw = Vector3(0.35, 1.05, -0.25)
			pose.tail = Vector3(0.6, 0.0, 0.6)
		"broke":
			# Shoved apart: arms thrown wide.
			pose.mid = Vector3(0.0, 0.9, 0.45)
			pose.dir = Vector3(0.2, 0.55, 0.8)
			pose.grip = -0.1
			pose.free = 1.0
			pose.claw = Vector3(0.15, 1.05, -0.6)
			pose.tail = Vector3(0.5, 0.0, 1.2)
		"deflect":
			if time <= float(rules.combat.deflect_last) + 0.5:
				# The staff high and aslant across him.
				pose.mid = Vector3(0.45, 1.08, 0.0)
				pose.dir = Vector3(0.15, 0.35, -0.92)
				pose.grip = -0.3
				pose.grip2 = 0.3
				pose.tail = Vector3(-0.5, 0.0, 1.2)
			else:
				# Caught nothing: it has dropped past and he after it.
				pose.mid = Vector3(0.5, 0.55, -0.1)
				pose.dir = Vector3(0.45, -0.55, -0.7)
				pose.grip = -0.3
				pose.grip2 = 0.15
				pose.lean = 0.45
				pose.tail = Vector3(0.4, 0.0, 1.4)
		"launched", "fall", "lie", "roll", "rise", "spring":
			# Close along the body, clear of the floor under it.
			pose.mid = Vector3(0.22, 0.8, 0.3)
			pose.dir = Vector3(0.05, 1.0, 0.1)
			pose.grip = -0.05
			pose.free = 1.0
			pose.claw = Vector3(0.1, 0.75, -0.45)
			pose.tail = Vector3(-0.2, 0.3, 0.2)
	if action == "roll":
		# Close to the line he rolls about, so that no turn takes it under.
		pose.mid = Vector3(0.02, 0.8, 0.12)
		pose.dir = Vector3(0.0, 1.0, 0.0)
	return pose
