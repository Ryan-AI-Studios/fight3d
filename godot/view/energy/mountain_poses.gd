# The rider's poses through Five Finger Mountain's scene: planting the staff, a
# hop, standing on its tip on one foot, sitting cross-legged, the hop down, and
# leaning on it through a yawn and a stretch. Poses are as monkey_strike.gd has
# them.
extends RefCounted

const MountainScene := preload("res://view/energy/mountain_scene.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")
const Strike := preload("res://view/monkey/monkey_strike.gd")


static func striker(t: float, height: float) -> Dictionary:
	var scale: float = height / MonkeyPose.TALL
	var pose: Dictionary = _pose(t)
	var riding: bool = t >= float(MountainScene.HOP) + 4.0 and t < float(MountainScene.EASED)
	if not riding:
		# Upright, its butt is on the floor: the hand holds it where that puts it.
		var stood: float = smoothstep(0.0, 30.0, t)
		var hand: Vector3 = pose.hand
		if t < float(MountainScene.HOP) + 4.0:
			hand.x = lerpf(hand.x, MountainScene.PLANTED / scale, stood)
			pose.hand = hand
		pose.grip = lerpf(float(pose.grip),
				hand.y * scale - MountainScene.TOP + MonkeyPose.HALF, stood)
	var out: Dictionary = Strike._out(pose, height)
	out.merge({"monkey": true, "tip": 0.0, "spin": 0.0, "lift": 0.0, "rides": riding}, true)
	return out


static func _make(over: Dictionary) -> Dictionary:
	return Strike._ready_pose().merged({"dir": Vector3.UP, "grip": 0.0, "grip2": 0.3, "free": 1.0,
			"glance": 0.0, "drive": 0.0, "yaw": 0.0}, true).merged(over, true)


static func _to(from: Dictionary, to: Dictionary, t: float, start: float, end: float) -> Dictionary:
	return Strike._blend(from, to, smoothstep(start, end, t), "straight")


static func _pose(t: float) -> Dictionary:
	var planted: Dictionary = _make({"hand": Vector3(0.45, 0.85, 0.02), "free": 0.0, "hip": 0.52,
			"lean": 0.2, "yaw": -0.2, "tail": Vector3(-0.3, 0.4, 1.8),
			"feet": [Vector3(0.24, 0.031, -0.26), Vector3(-0.26, 0.031, 0.26)]})
	var sprung: Dictionary = _make({"hand": Vector3(0.2, 1.1, 0.55), "claw": Vector3(0.2, 1.1, -0.55),
			"hip": 0.42, "lean": 0.25, "tail": Vector3(0.6, 0.3, 1.0),
			"feet": [Vector3(0.12, 0.22, -0.12), Vector3(-0.1, 0.3, 0.12)]})
	# One foot on the tip, the other drawn up, arms out to balance.
	var balanced: Dictionary = _make({"hand": Vector3(0.05, 1.02, 0.68),
			"claw": Vector3(0.1, 1.12, -0.66), "hip": 0.62, "lean": 0.04, "tail": Vector3(0.9, -0.2, 0.9),
			"feet": [Vector3(0.0, 0.031, -0.02), Vector3(-0.14, 0.34, 0.2)]})
	var sat: Dictionary = _make({"hand": Vector3(0.3, 0.36, 0.3), "claw": Vector3(0.3, 0.36, -0.3),
			"hip": 0.13, "lean": 0.14, "tail": Vector3(0.1, 2.7, 0.7),
			"feet": [Vector3(0.3, 0.07, 0.17), Vector3(0.24, 0.13, -0.17)]})
	var leaning: Dictionary = _make({"hand": Vector3(0.12, 0.95, 0.38), "claw": Vector3(0.05, 0.55, -0.3),
			"hip": 0.6, "lean": 0.04, "yaw": 0.15, "tilt": 0.14, "tail": Vector3(-0.2, 0.7, 1.6),
			"feet": [Vector3(0.14, 0.031, -0.2), Vector3(-0.1, 0.031, 0.18)]})
	var yawning: Dictionary = leaning.merged({"claw": Vector3(0.24, 1.3, -0.04), "lean": -0.2,
			"recline": 0.35, "hip": 0.66, "tail": Vector3(-0.5, 0.2, 1.0)}, true)
	var stretched: Dictionary = leaning.merged({"hand": Vector3(0.12, 1.3, 0.38),
			"claw": Vector3(-0.1, 1.72, -0.34), "lean": -0.28, "tilt": -0.05, "hip": 0.68}, true)
	var landed: Dictionary = leaning.merged({"hip": 0.4, "lean": 0.35, "tilt": 0.0}, true)
	if t < float(MountainScene.HOP):
		return _to(Strike._ready_pose(), planted, t, 0.0, 30.0)
	if t < float(MountainScene.GROW):
		var crouched: Dictionary = planted.merged({"hip": 0.34, "lean": 0.4}, true)
		if t < float(MountainScene.HOP) + 5.0:
			return _to(planted, crouched, t, float(MountainScene.HOP), float(MountainScene.HOP) + 4.0)
		return _to(sprung, balanced, t, float(MountainScene.GROW) - 6.0, float(MountainScene.GROW))
	if t < float(MountainScene.DOWN) - 14.0:
		var up: Dictionary = _to(balanced, sat, t, float(MountainScene.SIT), float(MountainScene.SIT) + 14.0)
		return up
	if t < float(MountainScene.DOWN):
		return _to(sat, sprung, t, float(MountainScene.DOWN) - 14.0, float(MountainScene.DOWN))
	if t < float(MountainScene.EASED):
		return _to(sprung, landed, t, float(MountainScene.DOWN), float(MountainScene.EASED) - 2.0)
	var yawn: float = float(MountainScene.YAWN)
	if t < yawn:
		return _to(landed, leaning, t, float(MountainScene.EASED), yawn)
	if t < yawn + 16.0:
		return _to(leaning, yawning, t, yawn, yawn + 10.0)
	return _to(yawning, stretched, t, yawn + 16.0, yawn + 24.0)
