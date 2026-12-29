# Struck down on his feet, a fighter crumples: he folds round the blow, his
# knees give, he drops onto them, caves in over one hip and tips into a heap
# that sinks into the rest on his side. Drawing only, on the finished model.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const LieClear := preload("res://view/model/lie_clear.gd")
const Keys := preload("res://view/model/crumple_keys.gd")

## Ticks in which the pose takes over from the blow's, and gives way again.
const TAKE: float = 3.0
const LEAVE: float = 10.0
## Where the head ends up: back, and to the side he tipped over.
const HEAD: Vector3 = Vector3(-0.707, 0.0, 0.707)
## How much of the trunk's bend each bone from the hips to the neck has.
const SPREAD: Array[float] = [0.3, 0.55, 0.8, 1.0]

## Ticks since the blow, or -1 when this is no crumple.
var time_down: float = -1.0
## By the match's tick, so that a rewound match draws what it drew.
var _seen: Dictionary = {}
var _falling: int = -1
var _lying: int = -1
var _weight: float = 0.0
var _last: float = 0.0
var _kept: Array[Quaternion] = []
var _shift := Vector3.ZERO


func reset() -> void:
	_seen.clear()
	_falling = -1
	_lying = -1
	_weight = 0.0
	_kept.clear()


# A blow starts a fall at tick 0; a throw and an Ultimate start it at 1.
func _clock(action: String, tick: int, time: float) -> float:
	var now: int = floori(time)
	var part: float = time - now
	if action == "fall":
		if tick == 0:
			_falling = 0
		elif _falling >= 0:
			_falling = tick
		elif _seen.has(now):
			_falling = tick
		_lying = -1
		if _falling < 0:
			return -1.0
		_seen[now] = true
		return maxf(tick - 1.0 + part, 0.0)
	if action == "lie" and (_falling >= 0 or _seen.has(now)):
		if _lying < 0 or now < _lying:
			_lying = now - tick
		_seen[now] = true
		return float(Keys.FALL + now - _lying) + part
	_falling = -1
	_lying = -1
	return -1.0


## Poses the whole model and its weapon, and says so; false leaves it alone.
## rest is the LieRest whose side pose the crumple ends in.
func apply(retarget: RefCounted, joints: Dictionary, fighter: Dictionary, time: float,
		floor_at: float, rest: RefCounted) -> bool:
	var step: float = clampf(time - _last, 0.0, 6.0)
	_last = time
	time_down = _clock(String(fighter.action), int(fighter.action_tick), time)
	var on: bool = time_down >= 0.0
	_weight = smoothstep(0.0, TAKE, time_down) if on else move_toward(_weight, 0.0, step / LEAVE)
	if _weight <= 0.0 and not on:
		_kept.clear()
		return false
	var rig: Rig = retarget.rig
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var weapon: Transform3D = held.affine_inverse() * rest.weapon_of(retarget)
	var posed: Array[Quaternion] = rest.read(rig)
	var hips: Vector3 = rig.at("Hips")
	var carried: Transform3D = held * weapon
	if on:
		carried = _solve(retarget, joints, weapon, floor_at, rest)
		_kept = rest.read(rig)
		_shift = rig.at("Hips")
	rest.blend(rig, posed, _kept, _weight)
	rig.place("Hips", hips.lerp(_shift, _weight))
	var socket: Vector3 = rig.at("WeaponR")
	var turned: Basis = rig.turned("RightHand")
	if _weight < 1.0:
		carried = Transform3D(turned, socket) * weapon
	carried = LieClear.weapon(retarget, carried, socket, joints, floor_at)
	rest.carry(retarget, carried)
	return true


# The pose of this tick, curved between the keys, and past the last of them on
# into the rest on its side. Returns the weapon.
func _solve(retarget: RefCounted, joints: Dictionary, weapon: Transform3D, floor_at: float,
		rest: RefCounted) -> Transform3D:
	var rig: Rig = retarget.rig
	var high: float = rig.rest("Hips").y
	var key: Dictionary = Keys.at(time_down)
	var carried: Transform3D = _pose(rig, key, high, floor_at, weapon, retarget.has_method("grow"),
			rest)
	var into: float = smoothstep(float(Keys.HEAP), float(Keys.REST), time_down)
	if into <= 0.0:
		return carried
	var heap: Array[Quaternion] = rest.read(rig)
	var at: Vector3 = rig.at("Hips")
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var in_hand: Transform3D = held.affine_inverse() * carried
	rest.rest_on(rig, "side", Vector3(at.x, floor_at, at.z), HEAD, weapon,
			retarget.has_method("grow"))
	var lain: Array[Quaternion] = rest.read(rig)
	var there: Vector3 = rig.at("Hips")
	var last_held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	rest.blend(rig, heap, lain, into)
	rig.place("Hips", at.lerp(there, into))
	# Turned bone by bone from the heap to the rest, a leg passes under the floor.
	LieClear.limbs(rig, floor_at, true)
	var lying: Transform3D = last_held * weapon
	var falling := Transform3D(rig.turned("RightHand"), rig.at("WeaponR")) * in_hand
	return falling.interpolate_with(lying, into)


static func _pose(rig: Rig, key: Dictionary, high: float, floor_at: float, weapon: Transform3D,
		staff: bool, rest: RefCounted) -> Transform3D:
	var yaw := Basis(Vector3.UP, deg_to_rad(key.yaw))
	var roll := Basis(Vector3.RIGHT, deg_to_rad(key.roll))
	var place: Callable = func(at: Vector3) -> Vector3: return at * high + Vector3.UP * floor_at
	rig.place("Hips", place.call(key.hips))
	var bend: Array[float] = []
	for share: float in SPREAD:
		bend.append(float(key.pitch) * share)
	bend.append(float(key.pitch) + float(key.neck) * 0.5)
	bend.append(float(key.pitch) + float(key.neck))
	var names: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]
	for i: int in names.size():
		# Forward is a turn about the body's own right, before it rolls onto it.
		rig.turn(names[i], yaw * roll * Basis(Vector3.BACK, -deg_to_rad(bend[i])))
	for side: String in ["Left", "Right"]:
		var out: float = -1.0 if side == "Left" else 1.0
		var short: String = side.left(1)
		rig.turn(side + "Shoulder", rig.turned("UpperChest"))
		var hip: Vector3 = rig.at(side + "UpperLeg")
		rig.reach(side + "UpperLeg", side + "LowerLeg", side + "Foot", place.call(key["foot" + short]),
				place.call(key["knee" + short]) - hip, Vector3.RIGHT)
		rig.turn(side + "Foot", Basis(Vector3.UP, deg_to_rad(float(key.toes)) * -out))
	for side: String in ["Left", "Right"]:
		var out: float = -1.0 if side == "Left" else 1.0
		var target: Vector3 = place.call(key["hand" + side.left(1)])
		rig.turn(side + "UpperArm", rig.turned(side + "Shoulder"))
		rig.reach(side + "UpperArm", side + "LowerArm", side + "Hand", target,
				rig.turned("UpperChest") * Vector3(-0.6, -0.4, out), Vector3.LEFT)
		var along: Vector3 = rig.at(side + "Hand") - rig.at(side + "LowerArm")
		# Near the floor the hand lies flat on it, or its fingers go through.
		var near: float = clampf((0.45 - float(key["hand" + side.left(1)].y)) / 0.25, 0.0, 1.0)
		var fingers: Vector3 = (rig.rest(side + "MiddleProximal") - rig.rest(side + "Hand")).normalized()
		var flat: Basis = rest.frame(Vector3(along.x, 0.0, along.z).normalized(), Vector3.UP) \
				* (rest.frame(fingers, Vector3.DOWN) as Basis).inverse()
		rig.turn(side + "Hand", rig.turned(side + "LowerArm").orthonormalized().slerp(flat, near))
	LieClear.limbs(rig, floor_at, true)
	var turned: Basis = rest.laid((key.staff as Vector3).normalized(), staff) * weapon.basis.inverse()
	rig.turn("RightHand", turned)
	return Transform3D(turned, rig.at("WeaponR")) * weapon
