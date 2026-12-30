# Struck down on his feet, a fighter crumples: he folds round the blow, his
# knees give, he drops onto them, caves in over one hip and comes to rest in a
# loose curl on that side, belly to the camera. He gets up over his hands and
# knees. Drawing only, on the finished model.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const LieClear := preload("res://view/model/lie_clear.gd")
const Keys := preload("res://view/model/crumple_keys.gd")
const HeldWeapon := preload("res://view/model/held_weapon.gd")

## Ticks in which the pose takes over from the blow's, and gives way again.
const TAKE: float = 7.0
const LEAVE: float = 10.0
## His elbows and knees stay this far up: fur and cloth round them are thick.
const THICK_UP: float = 0.11
## And his wrists, for the hands under them.
const HAND_UP: float = 0.115
## Higher while he gets up, or the weapon hand's knuckles dip as he rolls.
const HAND_UP_RISING: float = 0.13
## How much of the trunk's bend each bone from the hips to the neck has.
const SPREAD: Array[float] = [0.3, 0.55, 0.8, 1.0]
## How much of the head's droop to the side each of those bones, the neck and the
## head has: his neck gives, and the chest with it a little.
const DROOP: Array[float] = [0.0, 0.0, 0.0, 0.25, 0.9, 1.4]
## The staff leaves the hand as the hip lands, and lies still by the second.
const DROP: Vector2 = Vector2(13.0, 19.0)
## The part of getting up at which he is on his hands and knees, which is where a
## roll holds him; the ticks a roll takes to get him there; and the part from
## which the game's own stance takes over.
const KNEES: float = 0.6
const ROLLING: float = 6.0
const STAND: float = 0.7
## How much higher he comes early in a roll, in meters.
const HEAVE: float = 0.015
## The tail as it lies, falling last: see monkey/tail.gd.
const TAIL: Vector3 = Vector3(-0.3, 0.0, -2.8)
## And as it trails behind him while he gets up.
const TRAIL: Vector3 = Vector3(-0.6, 0.0, 0.3)
const TAIL_FALL: Vector2 = Vector2(20.0, 34.0)

## Ticks since the blow, or -1 when he is not falling or lying from a crumple.
var time_down: float = -1.0
var _weight: float = 0.0
var _last: float = 0.0
var _kept: Array[Quaternion] = []
var _shift := Vector3.ZERO
var _dropped := Transform3D.IDENTITY
var _loose: float = 0.0
var _tail: float = 0.0
var _trail: float = 0.0


func reset() -> void:
	_weight = 0.0
	_kept.clear()


## Poses the whole model and its weapon, and says so; false leaves it alone.
## rest is the LieRest whose helpers it shares, and record is how he went down:
## see fall_record.gd.
func apply(retarget: RefCounted, joints: Dictionary, fighter: Dictionary, time: float,
		floor_at: float, rest: RefCounted, record: Dictionary) -> bool:
	var step: float = clampf(time - _last, 0.0, 6.0)
	_last = time
	var action: String = fighter.action
	var on: bool = record.has("left") and action in ["fall", "lie", "roll", "rise",
			"spring"]
	# How far the picture is past the newer state: -1 to 0, a tick behind it.
	var into: float = float(record.get("into", 0.0))
	var tick: float = float(fighter.action_tick) + into + 1.0
	var key: Dictionary = {}
	time_down = -1.0
	if not on:
		_weight = move_toward(_weight, 0.0, step / LEAVE)
	elif action in ["roll", "rise", "spring"]:
		var done: float
		if action == "roll":
			done = KNEES * smoothstep(0.0, ROLLING, tick)
			_weight = 1.0
		else:
			done = clampf(tick / Keys.RISE, 0.0, 1.0)
			if record.rolled:
				done = lerpf(KNEES, 1.0, done)
			_weight = 1.0 - clampf((done - STAND) / (1.0 - STAND), 0.0, 1.0)
		key = Keys.up(minf(done, (Keys.RISING.back() as Dictionary).t), record.left)
		_loose = 1.0 - smoothstep(0.0, 0.4, done)
		_tail = 1.0 - smoothstep(STAND, 1.0, done)
		_trail = smoothstep(0.0, KNEES, done)
	else:
		# One count while he falls and lies, knocked out or not.
		time_down = maxf(float(record.ticks) + into, 0.0)
		_weight = clampf(time_down / TAKE, 0.0, 1.0)
		key = Keys.at(minf(time_down, Keys.REST), record.left)
		_loose = smoothstep(DROP.x, DROP.y, time_down)
		_tail = smoothstep(TAIL_FALL.x, TAIL_FALL.y, time_down)
		_trail = 0.0
	if _weight <= 0.0 and key.is_empty():
		_kept.clear()
		return false
	var rig: Rig = retarget.rig
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var weapon: Transform3D = held.affine_inverse() * HeldWeapon.of(retarget)
	var posed: Array[Quaternion] = rest.read(rig)
	var hips: Vector3 = rig.at("Hips")
	if not key.is_empty():
		var high: float = rig.rest("Hips").y
		var solved: Transform3D = _pose(rig, key, high, floor_at, weapon,
				retarget.has_method("grow"), rest, _loose,
				HAND_UP_RISING if action in ["roll", "rise", "spring"] else HAND_UP)
		_dropped = _lain(solved, high, floor_at, record.left, retarget.has_method("grow"), rest)
		_kept = rest.read(rig)
		_shift = rig.at("Hips")
	rest.blend(rig, posed, _kept, _weight)
	var share: float = smoothstep(0.0, 1.0, _weight)
	rig.place("Hips", hips.lerp(_shift, share))
	if action == "roll":
		# As he heaves over, an arm would pass under the floor between two keys.
		rig.place("Hips", rig.at("Hips")
				+ Vector3.UP * HEAVE * sin(PI * clampf(tick / ROLLING, 0.0, 1.0)))
	var socket: Vector3 = rig.at("WeaponR")
	var carried := Transform3D(rig.turned("RightHand"), socket)
	carried *= weapon
	if _weight < 1.0:
		LieClear.limbs(rig, floor_at, false, LieClear.JOINT, rig.rest("LeftFoot").y)
		carried = LieClear.weapon(retarget, carried, socket, joints, floor_at)
	var loose: float = _loose if on else _loose * share
	if loose > 0.0:
		# On the floor it rolls half a turn over as it settles.
		var rolled: Basis = _dropped.basis * Basis(Vector3.UP, PI * (1.0 - loose))
		carried = carried.interpolate_with(Transform3D(rolled, _dropped.origin), loose)
		carried = LieClear.above(retarget, carried, joints, floor_at)
	else:
		carried = LieClear.weapon(retarget, carried, socket, joints, floor_at)
	HeldWeapon.carry(retarget, carried)
	_open(rig, loose * share)
	_wag(rig, joints, _tail * share, _trail)
	return true


# The weapon hand's fingers, let go of the grip the pose gave them.
static func _open(rig: Rig, part: float) -> void:
	if part <= 0.0:
		return
	var skeleton: Skeleton3D = rig.skeleton
	for bone: int in skeleton.get_bone_count():
		if _finger(skeleton.get_bone_name(bone)):
			var rest: Quaternion = skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(bone,
					skeleton.get_bone_pose_rotation(bone).slerp(rest, part))


static func _finger(bone: String) -> bool:
	for name: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
		if bone.begins_with("Right" + name):
			return true
	return false


# Where the dropped weapon lies.
static func _lain(solved: Transform3D, high: float, floor_at: float, left: bool, staff: bool,
		rest: RefCounted) -> Transform3D:
	if not staff:
		return solved
	var flip := Vector3(1.0, 1.0, -1.0 if left else 1.0)
	var middle: Vector3 = Keys.ROD_AT * flip * high + Vector3.UP * (floor_at + LieClear.HELD)
	return Transform3D(rest.laid((Keys.ROD_ALONG * flip).normalized(), true), middle)


# The tail is made after the pose, from the stand-in's hips and shape: give it
# the body as it now lies, and let it sink into its curl. Getting up, it trails
# from hips held level, or his bent back would throw it straight up.
static func _wag(rig: Rig, joints: Dictionary, part: float, trail: float) -> void:
	if not joints.has("tail") or part <= 0.0:
		return
	var hips: Transform3D = joints.hips
	var body := Transform3D(rig.turned("Hips").orthonormalized().slerp(Basis.IDENTITY, trail),
			rig.at("Hips"))
	joints.hips = hips.interpolate_with(body, part)
	joints.tail = (joints.tail as Vector3).lerp(TAIL.lerp(TRAIL, trail), part)


static func _pose(rig: Rig, key: Dictionary, high: float, floor_at: float, weapon: Transform3D,
		staff: bool, rest: RefCounted, loose: float, low: float,
		ground: float = floor_at) -> Transform3D:
	var yaw := Basis(Vector3.UP, deg_to_rad(key.yaw))
	var roll := Basis(Vector3.RIGHT, deg_to_rad(key.roll))
	# A body turning over in the air turns as a whole, about its own twist.
	var over := Basis(Vector3.BACK, deg_to_rad(float(key.get("turn", 0.0))))
	var place: Callable = func(at: Vector3) -> Vector3: return at * high + Vector3.UP * floor_at
	rig.place("Hips", place.call(key.hips))
	var bend: Array[float] = []
	# seat leans the hips and all above them; only getting up asks for it.
	var seat: float = key.get("seat", 0.0)
	for share: float in SPREAD:
		bend.append(seat + float(key.pitch) * share)
	bend.append(seat + float(key.pitch) + float(key.neck) * 0.5)
	bend.append(seat + float(key.pitch) + float(key.neck))
	var names: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]
	var tilt: float = deg_to_rad(float(key.get("tilt", 0.0)))
	for i: int in names.size():
		# Forward is a turn about the body's own right, before it rolls onto it;
		# the head's own droop to the side comes with the roll.
		var droop := Basis(Vector3.RIGHT, tilt * DROOP[i])
		rig.turn(names[i], over * yaw * droop * roll * Basis(Vector3.BACK, -deg_to_rad(bend[i])))
	for side: String in ["Left", "Right"]:
		var out: float = -1.0 if side == "Left" else 1.0
		var short: String = side.left(1)
		rig.turn(side + "Shoulder", rig.turned("UpperChest"))
		var hip: Vector3 = rig.at(side + "UpperLeg")
		var foot: Vector3 = place.call(key["foot" + short])
		foot.y = maxf(foot.y, ground + rig.rest(side + "Foot").y)
		rig.reach(side + "UpperLeg", side + "LowerLeg", side + "Foot", foot,
				place.call(key["knee" + short]) - hip, Vector3.RIGHT)
		rig.turn(side + "Foot", over * Basis(Vector3.UP, deg_to_rad(float(key.toes)) * -out))
	for side: String in ["Left", "Right"]:
		var out: float = -1.0 if side == "Left" else 1.0
		var target: Vector3 = place.call(key["hand" + side.left(1)])
		target.y = maxf(target.y, ground + low)
		rig.turn(side + "UpperArm", rig.turned(side + "Shoulder"))
		rig.reach(side + "UpperArm", side + "LowerArm", side + "Hand", target,
				rig.turned("UpperChest") * Vector3(-0.6, -0.4, out), Vector3.LEFT)
		# Near the floor the hand lies flat on it, or its fingers go through.
		var near: float = 0.0 if key.has("airborne") \
				else clampf((0.45 - float(key["hand" + side.left(1)].y)) / 0.25, 0.0, 1.0)
		if near <= 0.0:
			rig.turn(side + "Hand", rig.turned(side + "LowerArm").orthonormalized())
			continue
		var along: Vector3 = rig.at(side + "Hand") - rig.at(side + "LowerArm")
		var ahead := Vector3(along.x, 0.0, along.z)
		# A forearm straight down leans no way: the chest's front, then.
		if ahead.length() < 0.001:
			ahead = rig.turned("UpperChest") * Vector3.RIGHT
			ahead.y = 0.0
		# Lying flat, the front looks straight up: the way he is long, then.
		if ahead.length() < 0.001:
			ahead = rig.turned("UpperChest") * Vector3.UP
			ahead.y = 0.0
		var fingers: Vector3 = (rig.rest(side + "MiddleProximal") - rig.rest(side + "Hand")).normalized()
		var flat: Basis = rest.frame(ahead.normalized(), Vector3.UP) \
				* (rest.frame(fingers, Vector3.DOWN) as Basis).inverse()
		rig.turn(side + "Hand", rig.turned(side + "LowerArm").orthonormalized().slerp(flat, near))
	LieClear.limbs(rig, ground, true, THICK_UP, rig.rest("LeftFoot").y)
	# The weapon hand turns with what it holds, until it has let go and lies open.
	var turned: Basis = rest.laid((key.staff as Vector3).normalized(), staff) * weapon.basis.inverse()
	turned = turned.orthonormalized().slerp(rig.turned("RightHand").orthonormalized(), loose)
	rig.turn("RightHand", turned)
	return Transform3D(turned, rig.at("WeaponR")) * weapon
