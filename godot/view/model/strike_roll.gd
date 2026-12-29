# A strike starts in the hips and rolls up: the hips turn first, the chest after
# them, on the stand-in's joints before the model is posed to them. Nothing after
# this turns the chest to make room.
extends RefCounted

const AttackPose := preload("res://view/attack_pose.gd")

## Only these strikes yet.
const FIRST: Array[String] = ["Straight Cut", "First Wind", "Lazy Swing", "Pole Drop"]
## How many ticks ahead of the hands the hips and the chest are.
const HIPS_LEAD: float = 3.0
const CHEST_LEAD: float = 1.0
## The share of a level cut's chest turn the hips take, and the most they turn.
const SHARE: float = 0.7
const MOST: float = 0.79
## Turns, in radians, where the stand-in's own chest does not show the way.
const LEVEL: float = 0.52
const DOWN: float = 0.28
const DOWN_CHEST: float = 0.14


## joints turned for the strike named, attack_time ticks into it, or as they were.
static func into(retarget: RefCounted, joints: Dictionary, attack: String, move: Dictionary,
		attack_time: float) -> Dictionary:
	if move.is_empty() or not FIRST.has(attack):
		return joints
	var total: float = float(move.total)
	# The chest is not turned for room by anything that comes after.
	retarget.arms.firm = smoothstep(0.0, 3.0, attack_time) \
			* (1.0 - smoothstep(total - 5.0, total, attack_time))
	var begun: float = smoothstep(0.0, 3.0, attack_time)
	var level: bool = move.kind == "horizontal"
	var hips: float = DOWN * _through(move, attack_time + HIPS_LEAD)
	var chest: float = DOWN_CHEST * _through(move, attack_time + CHEST_LEAD)
	if level and retarget.get("staff") == null:
		# His stand-in turns its chest in a level cut: the hips go ahead of that.
		var now: float = _stood(move, attack_time)
		var ahead: float = _stood(move, attack_time + CHEST_LEAD)
		hips = clampf(SHARE * _stood(move, attack_time + HIPS_LEAD), -MOST, MOST)
		chest = ahead - now
	elif level:
		hips = LEVEL * _through(move, attack_time + HIPS_LEAD)
		chest = 0.0
	var out: Dictionary = joints.duplicate()
	var low: Transform3D = joints.hips
	var high: Transform3D = joints.trunk
	out.hips = Transform3D(Basis(Vector3.UP, hips * begun) * low.basis, low.origin)
	out.trunk = Transform3D(Basis(Vector3.UP, chest * begun) * high.basis, high.origin)
	return out


static func _stood(move: Dictionary, time: float) -> float:
	return float(AttackPose.at(move, minf(time, float(move.total)), 1.7).get("yaw", 0.0))


# From turned away, -1, through to the far side, 1, and back to nothing.
static func _through(move: Dictionary, time: float) -> float:
	var contact: float = float(move.start) - 1.0
	var swing: float = maxf(contact - 4.0, 1.0)
	var end: float = contact + float(move.live)
	var keys: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(swing * 0.55, -1.0),
			Vector2(swing, -1.0), Vector2(contact, 0.4), Vector2(end + 4.0, 1.0),
			Vector2(float(move.total), 0.0)]
	for i: int in range(1, keys.size()):
		if time <= keys[i].x:
			return lerpf(keys[i - 1].y, keys[i].y, smoothstep(keys[i - 1].x, keys[i].x, time))
	return 0.0
