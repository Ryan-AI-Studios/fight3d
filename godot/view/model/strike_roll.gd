# A strike starts in the hips and rolls up: the hips turn first, the chest after
# them, on the stand-in's joints before the model is posed to them. Nothing after
# this turns the chest to make room. All of it is read off the attack time, so a
# stopped tick is a stopped body.
extends RefCounted

## Only these strikes yet. Headings in degrees, left of the opponent is positive,
## wound up, at the hit and followed through: hips, then chest.
const FIRST: Dictionary = {
	"Straight Cut": [Vector3(-8.0, 8.0, 10.0), Vector3(-8.0, 5.0, 9.0)],
	"First Wind": [Vector3(-28.0, 20.0, 45.0), Vector3(-40.0, 13.0, 65.0)],
	"Lazy Swing": [Vector3(-40.0, 18.0, 42.0), Vector3(-69.0, -12.0, 49.0)],
	"Pole Drop": [Vector3(10.0, -8.0, -18.0), Vector3(4.0, -8.0, -38.0)],
}
## The most a chest is turned ahead of or behind its hips.
const APART: float = 45.0
## The hips are already slowing at the hit: the share of their pace they keep.
const HIPS_SLOW: float = 0.4
## This cut drives forward and drops from the back foot, the trunk folding over
## the hips: meters, meters and radians. The other drop is bent so far already
## that the same would put his face in his hands.
const DRIVEN: Array[String] = ["Straight Cut"]
const DRIVE: float = 0.07
const DROP: float = 0.06
const FOLD: float = 0.14
## The back heel's lift, in radians, and how much of the hips' turn its foot
## takes on its toes.
const HEEL_UP: float = 0.5
const HEEL_TURN: float = 0.6
## The held hands draw this much further back while the hips already come on.
const DRAW: float = 0.06


## joints turned for the strike named, attack_time ticks into it, or as they were.
static func into(retarget: RefCounted, joints: Dictionary, attack: String, move: Dictionary,
		attack_time: float) -> Dictionary:
	if move.is_empty() or not FIRST.has(attack):
		return joints
	var total: float = float(move.total)
	# The tick the blow is stopped on.
	var hit: float = float(move.start) - 1.0
	var wound: float = hit * 0.5
	var home: float = 1.0 - smoothstep(hit + 6.0, total, attack_time)
	# The chest is not turned for room by anything that comes after.
	retarget.arms.firm = smoothstep(0.0, 3.0, attack_time) \
			* (1.0 - smoothstep(total - 5.0, total, attack_time))
	var keys: Array = FIRST[attack]
	var out: Dictionary = joints.duplicate()
	var down: bool = move.kind != "horizontal"
	var drive: float = smoothstep(hit - 5.0, hit, attack_time) * home if DRIVEN.has(attack) else 0.0
	var low: Transform3D = joints.hips
	var high: Transform3D = joints.trunk
	# The hips are the last to turn away and the first to come back.
	out.hips = _headed(low, _turn(keys[0], [hit - 9.0, hit, hit + 4.0], attack_time, HIPS_SLOW),
			smoothstep(1.0, hit - 8.0, attack_time) * home)
	out.trunk = _headed(high, _turn(keys[1], [hit - 5.0, hit, hit + 7.0], attack_time, 1.0),
			smoothstep(0.0, wound, attack_time) * home)
	var apart: float = rad_to_deg(angle_difference(_heading(out.hips), _heading(out.trunk)))
	out.trunk = _headed(out.trunk, rad_to_deg(_heading(out.hips))
			+ clampf(apart, -APART, APART), 1.0)
	out.hips.origin += Vector3(DRIVE, -DROP, 0.0) * drive
	out.trunk.basis = out.trunk.basis * Basis(Vector3.BACK, -FOLD * drive)
	var ankles: Array = joints.ankles
	var rear: float = 0.0 if (ankles[0] as Vector3).x < (ankles[1] as Vector3).x else 1.0
	var turn: float = 0.0 if down else HEEL_TURN * maxf(_heading(out.hips), 0.0)
	out.heel = Vector3(rear, HEEL_UP * smoothstep(hit - 6.0, hit, attack_time) * home, turn)
	var draw := Vector3.LEFT * DRAW * smoothstep(hit - 9.0, hit - 3.0, attack_time) \
			* (1.0 - smoothstep(hit - 3.0, hit, attack_time))
	for name: String in ["sword", "staff"]:
		if out.has(name):
			var held: Transform3D = out[name]
			held.origin += draw
			out[name] = held
	if out.has("off_hand"):
		out.off_hand += draw
	return out


# joint turned about the upright toward the heading, by this much of the way.
static func _headed(joint: Transform3D, heading: float, much: float) -> Transform3D:
	var by: float = angle_difference(_heading(joint), deg_to_rad(heading)) * much
	return Transform3D(Basis(Vector3.UP, by) * joint.basis, joint.origin)


static func _heading(joint: Transform3D) -> float:
	var ahead: Vector3 = joint.basis * Vector3.RIGHT
	return atan2(-ahead.z, ahead.x)


# A curve through the three headings at these times that never overshoots one and
# never stops between two that go the same way.
static func _turn(keys: Vector3, at: Array, time: float, pace: float) -> float:
	if time <= at[0]:
		return keys.x
	if time >= at[2]:
		return keys.z
	var first: float = (keys.y - keys.x) / (at[1] - at[0])
	var then: float = (keys.z - keys.y) / (at[2] - at[1])
	var middle: float = 2.0 * first * then / (first + then) if first * then > 0.0 else 0.0
	middle *= pace
	var i: int = 0 if time < at[1] else 1
	var span: float = at[i + 1] - at[i]
	var part: float = (time - at[i]) / span
	var square: float = part * part
	var cube: float = square * part
	var from: float = keys[i]
	var to: float = keys[i + 1]
	var out_of: float = 0.0 if i == 0 else middle
	var into_it: float = middle if i == 0 else 0.0
	return (2.0 * cube - 3.0 * square + 1.0) * from + (cube - 2.0 * square + part) * span * out_of \
			+ (-2.0 * cube + 3.0 * square) * to + (cube - square) * span * into_it
