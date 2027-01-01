# What get_up.gd does where he touches the floor: the back he rolls up and the
# hand laid flat to carry him.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const LieClear := preload("res://view/model/lie_clear.gd")
const ElbowRange := preload("res://view/model/elbow_range.gd")
const MonkeyStaff := preload("res://view/monkey/monkey_staff.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")

## The hand slides no nearer an end of the staff than this share of its half.
const GRIPS: float = 0.85

const FINGERS: Array[String] = ["Thumb", "Index", "Middle", "Ring", "Little"]
const SPREAD: Dictionary = {"LeftThumbProximal": -30.0, "LeftIndexProximal": -14.0,
		"LeftRingProximal": 12.0, "LeftLittleProximal": 24.0}
## What of his back may carry him as he rolls up it, and how far each bone is
## from the skin, in metres.
const CONTACT: Dictionary = {"Hips": 0.10, "Spine": 0.09, "Chest": 0.10, "UpperChest": 0.10,
		"LeftUpperArm": 0.07, "RightUpperArm": 0.07, "Neck": 0.05, "Head": 0.14}
## The staff's seat reaches this much further round its hips.
const FUR: float = 0.05
## A kick-up rests on the shoulders with the chin tucked: less for the head, so
## that they come down to the floor and it does not hold them off.
const KICKED_HEAD: float = 0.075
const SHOULDERS: float = -0.62
## The upper arm's radius and the staff's, and a swing of the elbow and how many
## of them are tried each way.
const ARM_CLEAR: float = 0.08
## The push off the shoulder comes on over this depth: all at once, the hand
## would jump as the staff comes near.
const ARM_SOFT: float = 0.04
const SWING: float = 0.14
const SWINGS: int = 9
## Out of the handspring's squat the staff turns and slides evenly to the guard
## over these ticks, from where the hand has it planted to where the guard does.
const SPRING_SWINGS := Vector2(16.0, 20.0)
const SPRING_GRIPS := Vector2(-0.4, 0.33)
## The get-up's own way from the end of the staff, planted, to the guard's hold:
## evenly, or the staff would shoot through the fist as its end left the floor.
const RISE_SWINGS := Vector2(9.5, 14.0)
const RISE_GRIPS := Vector2(-0.45, -MonkeyPose.GRIP)


## Moves the key's hips so that the lowest of his back is on the floor, and, if
## held, his shoulders stay where they lay: he rolls up it instead of lifting.
static func pin(rig: Rig, key: Dictionary, high: float, floor_at: float, amount: float,
		held: bool) -> void:
	var low: float = INF
	for bone: String in CONTACT:
		var thick: float = KICKED_HEAD if held and bone == "Head" else float(CONTACT[bone])
		low = minf(low, rig.at(bone).y - floor_at - thick
				- (0.0 if held or bone not in ["Hips", "Spine"] else FUR))
	var along: float = 0.0
	if held:
		along = SHOULDERS - (rig.at("LeftUpperArm").x + rig.at("RightUpperArm").x) * 0.5
	key.hips += Vector3(along, -low, 0.0) * amount / high


## The free hand laid on the floor, palm down and fingers spread, by this much.
## The art's hands hang at rest, so the palm is found from the thumb's side.
static func press(rig: Rig, rest: RefCounted, part: float,
		toward: Vector3 = Vector3.RIGHT) -> void:
	if part <= 0.0 or rig.id("LeftThumbProximal") < 0:
		return
	var wrist: Vector3 = rig.rest("LeftHand")
	var fingers: Vector3 = (rig.rest("LeftMiddleProximal") - wrist).normalized()
	var palm: Vector3 = fingers.cross(rig.rest("LeftThumbProximal") - wrist).normalized()
	var flat: Basis = rest.frame(toward, Vector3.DOWN) \
			* (rest.frame(fingers, palm) as Basis).inverse()
	rig.turn("LeftHand", rig.turned("LeftHand").orthonormalized().slerp(flat.orthonormalized(), part))
	# A fist opens first, or only the knuckles would turn.
	var skeleton: Skeleton3D = rig.skeleton
	for finger: String in FINGERS:
		for joint: String in ["Proximal", "Intermediate", "Distal"]:
			var id: int = skeleton.find_bone("Left" + finger + joint)
			if id >= 0:
				skeleton.set_bone_pose_rotation(id, skeleton.get_bone_pose_rotation(id).slerp(
						skeleton.get_bone_rest(id).basis.get_rotation_quaternion(), part))
	for bone: String in SPREAD:
		if rig.id(bone) >= 0:
			rig.turn(bone, Basis(Vector3.UP, deg_to_rad(float(SPREAD[bone]) * part))
					* rig.turned(bone).orthonormalized())


## The ticks of the get-up over which the range lets the right arm go. On the
## first it is still out of range and brought in. From the next it is in range
## and keeps a swing dying away to nothing on the last: two thirds of this many
## degrees, then one third. At once, the upper arm turned 50 degrees in a tick.
const LETS_GO := Vector2(11.0, 14.0)
const SWUNG: float = 34.0


## Swings each elbow round its arm's line until it is where an elbow can be; the
## hands stay as they are. rising is the get-up's tick, where it is one.
static func elbows(rig: Rig, rising: float = 0.0) -> void:
	var lingers: float = 0.0
	if rising > LETS_GO.x:
		lingers = deg_to_rad(SWUNG) * clampf((LETS_GO.y - rising) / (LETS_GO.y - LETS_GO.x), 0.0, 1.0)
	var chest: Basis = rig.turned("UpperChest").orthonormalized()
	for side: float in [-1.0, 1.0]:
		var arm: String = "Left" if side < 0.0 else "Right"
		var shoulder: Vector3 = rig.at(arm + "UpperArm")
		var elbow: Vector3 = rig.at(arm + "LowerArm")
		var hand: Vector3 = rig.at(arm + "Hand")
		var out: Vector3 = ElbowRange.outside(shoulder, elbow, hand, chest, side)
		if maxf(out.x, maxf(out.y, out.z)) <= 0.0:
			if side > 0.0 and lingers != 0.0:
				var kept: Basis = rig.turned(arm + "Hand")
				rig.turn(arm + "UpperArm", Basis((hand - shoulder).normalized(), lingers)
						* rig.turned(arm + "UpperArm"))
				rig.turn(arm + "Hand", kept)
			continue
		var turned: Basis = rig.turned(arm + "Hand")
		rig.reach(arm + "UpperArm", arm + "LowerArm", arm + "Hand", hand, ElbowRange.pole(shoulder,
				hand, chest, side, elbow - shoulder, shoulder.distance_to(elbow),
				elbow.distance_to(hand)), Vector3.LEFT)
		rig.turn(arm + "Hand", turned)


## The staff slid along itself toward its lower end's being on the floor: by
## plant from above it, and by clear from under it, where turning it level
## instead would jerk it round.
static func planted(carried: Transform3D, joints: Dictionary, floor_at: float,
		plant: float, clear: float) -> Transform3D:
	var along: Vector3 = carried.basis.y.normalized()
	along *= 1.0 if along.y > 0.0 else -1.0
	var half: float = MonkeyStaff.half(joints.get("grown", 0.0))
	var short: float = floor_at + LieClear.HELD - (carried.origin.y - along.y * half)
	var out: Transform3D = carried
	var slide: float = clampf(short / maxf(along.y, 0.3), -half * GRIPS, half * GRIPS)
	out.origin += along * slide * (clear if short > 0.0 else plant)
	return out


## Where the staff points on its way from one direction to the other.
static func aim(from: Vector3, to: Vector3, tick: float) -> Vector3:
	return from.normalized().slerp(to.normalized(), _swung(tick))


## The staff slid along itself to where the hand should be holding it by now.
static func regripped(carried: Transform3D, hand: Vector3, tick: float,
		over: Vector2 = SPRING_SWINGS, grips: Vector2 = SPRING_GRIPS) -> Transform3D:
	var along: Vector3 = carried.basis.y.normalized()
	var out: Transform3D = carried
	out.origin += along * ((hand - carried.origin).dot(along)
			- lerpf(grips.x, grips.y, _swung(tick, over)))
	return out


## The way to the guard's hold, once it has begun. A spring goes by its hand,
## the get-up by the palm's socket, as the check measures it.
static func to_guard(carried: Transform3D, rig: Rig, tick: float, spring: bool) -> Transform3D:
	var over: Vector2 = SPRING_SWINGS if spring else RISE_SWINGS
	if tick <= over.x:
		return carried
	return regripped(carried, rig.at("RightHand" if spring else "WeaponR"), tick, over,
			SPRING_GRIPS if spring else RISE_GRIPS)


static func _swung(tick: float, over: Vector2 = SPRING_SWINGS) -> float:
	return clampf((tick - over.x) / (over.y - over.x), 0.0, 1.0)


## Gets the staff arm out of the staff: fist and staff move sideways until the
## staff passes outside the shoulder, then the elbow swings round the line from
## shoulder to hand. ends are the staff's two, in the rig's space; returns how
## far the staff was moved.
static func off_staff(rig: Rig, ends: Array[Vector3]) -> Vector3:
	var shoulder: Vector3 = rig.at("RightUpperArm")
	var turned: Basis = rig.turned("RightHand")
	var shift: Vector3 = _past(shoulder, ends)
	ends = [ends[0] + shift, ends[1] + shift]
	var hand: Vector3 = rig.at("RightHand")
	if shift != Vector3.ZERO:
		rig.reach("RightUpperArm", "RightLowerArm", "RightHand", hand + shift,
				rig.at("RightLowerArm") - shoulder, Vector3.LEFT)
		rig.turn("RightHand", turned)
		hand = rig.at("RightHand")
	var elbow: Vector3 = rig.at("RightLowerArm")
	if _gap(shoulder, elbow, ends) >= ARM_CLEAR:
		return shift
	var line: Vector3 = (hand - shoulder).normalized()
	var away: Vector3 = elbow - Geometry3D.get_closest_points_between_segments(shoulder, elbow,
			ends[0], ends[1])[1]
	# The way round that leads off the staff, tried first for every size of swing.
	var first: float = 1.0 if line.cross(elbow - shoulder).dot(away) >= 0.0 else -1.0
	var best: Vector3 = elbow
	for step: int in range(1, SWINGS + 1):
		for way: float in [first, -first]:
			var there: Vector3 = shoulder + (elbow - shoulder).rotated(line, way * step * SWING)
			if _gap(shoulder, there, ends) > _gap(shoulder, best, ends):
				best = there
		if _gap(shoulder, best, ends) >= ARM_CLEAR:
			break
	rig.reach("RightUpperArm", "RightLowerArm", "RightHand", hand, best - shoulder, Vector3.LEFT)
	rig.turn("RightHand", turned)
	return shift


# How far sideways the staff has to go to pass outside the shoulder.
static func _past(shoulder: Vector3, ends: Array[Vector3]) -> Vector3:
	var off: Vector3 = Geometry3D.get_closest_point_to_segment(shoulder, ends[0], ends[1]) - shoulder
	if off.length() >= ARM_CLEAR:
		return Vector3.ZERO
	# Away from the shoulder, and outward when it runs right through it.
	var along: Vector3 = (ends[1] - ends[0]).normalized()
	# Level and square to the staff, and outward for the right arm unless the
	# staff itself runs out that way.
	var away: Vector3 = along.cross(Vector3.UP)
	if away.length_squared() < 1e-6:
		away = Vector3.BACK
	away = away.normalized()
	if away.dot(off + Vector3.BACK * 0.1) < 0.0:
		away = -away
	var side: float = off.dot(away)
	var want: float = sqrt(maxf(ARM_CLEAR * ARM_CLEAR - (off - away * side).length_squared(), 0.0))
	return away * maxf(want - side, 0.0) * smoothstep(0.0, ARM_SOFT, ARM_CLEAR - off.length())


# How near the upper arm's bone comes to the staff's line.
static func _gap(shoulder: Vector3, elbow: Vector3, ends: Array[Vector3]) -> float:
	var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(shoulder, elbow,
			ends[0], ends[1])
	return near[0].distance_to(near[1])
