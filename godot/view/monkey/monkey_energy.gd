# How the staff fighter attacks, his Energy moves here and every other in
# monkey_strike.gd. A pebble leaves his free hand with the staff
# standing beside him; the pillar is the staff itself, run out along the line the
# rules give the beam; the Ultimate's first strike is an overhead with a hop
# that only the eye sees. Poses are as monkey_strike.gd has them.
extends RefCounted

const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")
const Strike := preload("res://view/monkey/monkey_strike.gd")
const Cast := preload("res://view/cast_pose.gd")
const Units := preload("res://view/units.gd")
## His jade, which brightens with his bar and his Energy moves.
const Jade := preload("res://view/monkey/jade_glow.gd")

## Ticks of the last fast part of a throw.
const FLING: float = 5.0
## How far the staff's near end is behind the right hand when it is thrust out,
## and where that hand is, forward of his middle.
const PILLAR_HAND: float = -0.02
const PILLAR_GRIP: float = -0.72
## How far the live pillar pushes his hands back, in meters.
const PUSH: float = 0.07
## The hop of the Ultimate's first strike, in meters.
const HOP: float = 0.5


static func is_own(move: Dictionary) -> bool:
	return move.has("cast") or int(move.get("ultimate", 0)) != 0


## time is the attack tick minus one, plus the fraction toward the next tick.
static func at(move: Dictionary, time: float, height: float, base: Dictionary,
		chest: Vector3) -> Dictionary:
	if not is_own(move):
		return Strike.at(move, time, height, base, chest)
	if int(move.get("ultimate", 0)) != 0:
		return _leaping(move, time, height, base, chest)
	var pose: Dictionary = _pillar(move, time) if move.cast == "beam" else _spit(move, time, height)
	return Strike._out(pose, height)


static func _leaping(move: Dictionary, time: float, height: float, base: Dictionary,
		chest: Vector3) -> Dictionary:
	var out: Dictionary = Strike.at(move, time, height, base, chest)
	var start: float = float(move.start) - 1.0
	# Off the floor after the gathering, and down on it as the blow lands.
	var up: float = HOP * height / MonkeyPose.TALL * sin(PI * clampf((time - 5.0) / (start - 5.0),
			0.0, 1.0))
	out.lift = float(out.get("lift", 0.0)) + up
	if out.has("feet"):
		out.feet = [(out.feet[0] as Vector3) + Vector3(0.0, up * 1.5, 0.0),
				(out.feet[1] as Vector3) + Vector3(0.0, up * 1.2, 0.0)]
	return out


# Gathered behind him in the free hand, then flung low and forward. The staff
# stands on the floor beside him meanwhile.
static func _spit(move: Dictionary, time: float, height: float) -> Dictionary:
	var ready: Dictionary = Strike._ready_pose()
	var held: Dictionary = {"hand": Vector3(0.02, 0.7, 0.46),
			"dir": Vector3(0.04, 1.0, 0.08).normalized(), "grip": 0.62 - MonkeyPose.HALF,
			"grip2": 0.3, "free": 1.0, "elbow_low": 1.0}
	var drawn: Dictionary = ready.merged(held, true).merged({"claw": Vector3(-0.42, 0.72, -0.34),
			"hip": 0.5, "lean": 0.12, "yaw": 0.6, "glance": 0.7,
			"tail": Vector3(0.4, -0.7, 1.4)}, true)
	# At release the palm is where the rules make the shot, half of him up.
	var scale: float = height / MonkeyPose.TALL
	var flung: Dictionary = ready.merged(held, true).merged({
			"claw": Vector3(float(move.throws) / Units.METER, height * 0.52, -0.08) / scale,
			"hip": 0.5, "lean": 0.42, "yaw": -0.35, "glance": 0.0,
			"tail": Vector3(-0.3, 0.6, 1.0)}, true)
	var done: Dictionary = flung.merged({"claw": Vector3(0.42, 1.12, 0.12), "lean": 0.3}, true)
	var start: float = float(move.start) - 1.0
	var swing: float = start - FLING
	if time < swing:
		return Strike._blend(ready, drawn, smoothstep(0.0, 1.0, time / (swing * 0.7)), "straight")
	if time < start:
		return Strike._blend(drawn, flung, pow((time - swing) / FLING, 1.3), "straight")
	if time < start + 8.0:
		return Strike._blend(flung, done, smoothstep(0.0, 1.0, (time - start) / 8.0), "straight")
	var back: float = smoothstep(start + 12.0, float(move.total) - 1.0, time)
	return Strike._blend(done, ready, back, "straight")


# A spear thrust of the whole body: drawn straight back over the rear leg, then
# driven side-on, the rear hand just before its shoulder and the front arm all
# but straight along the staff. He stands tall enough for it to leave at his chest.
static func _pillar(move: Dictionary, time: float) -> Dictionary:
	var ready: Dictionary = Strike._ready_pose()
	var level: float = MonkeyPose.TALL * Cast.BEAM_HEIGHT
	var drawn: Dictionary = ready.merged({"hand": Vector3(-0.44, level - 0.22, 0.42),
			"dir": Vector3(1.0, 0.04, -0.06).normalized(), "grip": -0.5, "grip2": -0.08,
			"free": 0.0, "elbow_low": 1.0, "hip": 0.62, "drive": -0.14, "lean": 0.08, "yaw": -0.3, "twist": -0.05,
			"glance": 0.6, "tail": Vector3(0.5, 0.3, 1.2),
			"feet": [Vector3(0.3, 0.031, -0.24), Vector3(-0.45, 0.031, 0.28)]}, true)
	var thrust: Dictionary = ready.merged({"hand": Vector3(PILLAR_HAND, level, 0.04),
			"dir": Vector3.RIGHT, "grip": PILLAR_GRIP, "grip2": -0.06, "free": 0.0, "hip": 0.66,
			"drive": -0.15, "lean": 0.0, "recline": -0.2, "yaw": -0.8, "twist": -0.15,
			"elbow_low": 1.0, "glance": 0.0,
			"tail": Vector3(-0.3, 0.0, 0.7),
			"feet": [Vector3(0.24, 0.031, -0.24), Vector3(-0.4, 0.031, 0.26)]}, true)
	# The pillar's weight comes back through both arms into the rear foot.
	var pushed: Dictionary = thrust.merged({"hand": Vector3(PILLAR_HAND - PUSH, level, 0.04),
			"drive": -0.21, "recline": -0.17, "hip": 0.64}, true)
	var start: float = float(move.start) - 1.0
	var end: float = start + float(move.live)
	var swing: float = start - FLING
	if time < swing:
		var pose: Dictionary = Strike._blend(ready, drawn,
				smoothstep(0.0, 1.0, time / (swing * 0.6)), "straight")
		pose.hip = float(pose.hip) - 0.04 * clampf(time / swing, 0.0, 1.0)
		return pose
	if time < start:
		var coiled: Dictionary = drawn.merged({"hip": 0.58}, true)
		return Strike._blend(coiled, thrust, pow((time - swing) / FLING, 1.3), "straight")
	if time < end + 8.0:
		return Strike._blend(thrust, pushed, smoothstep(start, start + 6.0, time), "straight")
	var back: float = smoothstep(end + 8.0, float(move.total) - 1.0, time)
	return Strike._blend(pushed, ready, back, "straight")
