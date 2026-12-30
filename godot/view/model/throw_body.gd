# Both bodies of a throw, posed over the finished models from the throw's tables:
# hips first, then the back bone by bone, the legs, and the arms to where the
# hands hold. Everything comes from the count of ticks, so a rewind draws the
# same, and neither body reads the other's bones. Drawing only.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Keys := preload("res://view/model/throw_keys.gd")
const Crumple := preload("res://view/model/crumple.gd")
const LieClear := preload("res://view/model/lie_clear.gd")
const HeldWeapon := preload("res://view/model/held_weapon.gd")

## Ticks in which the pose takes over at the grab, and the counts over which the
## thrower gives his back to his guard: the last past the toss, when he is free.
const TAKE: float = 3.0
const RECOVER: float = 30.0
const GUARDED: float = 39.0
## Ticks of lying that the landing shape is left to be eased from.
const TOUCHED: int = 12
## Where a thrown body's hips lie, from the fighter's own place, facing +x.
const LIE := Vector3(-0.16, 0.17, 0.0)
## How far from a staff's middle each hand holds it.
const GRIPS: float = 0.34
## How much of the back's bend each of Spine, Chest and UpperChest has, and of
## the chest's turn from the hips.
const BEND: Array[float] = [0.4, 0.75, 1.0]
const TURN: Array[float] = [0.3, 0.65, 1.0]
## Poses a thrower or a thrown fighter whose record carries a throw: "role",
## "t" for the count, and "frame", the throw's own frame as the model sees it.
## Says whether the pose is all there is; lying, it leaves its shape for the
## rest to be eased from and says false.
static func apply(retarget: RefCounted, joints: Dictionary, record: Dictionary, floor_at: float,
		rest: RefCounted) -> bool:
	if not record.has("throw") or record.throw.t >= Keys.END + TOUCHED:
		return false
	var told: Dictionary = record.throw
	var rig: Rig = retarget.rig
	var t: float = told.t
	var thrown: bool = told.role == "thrown"
	var keys: GDScript = Keys.SETS[told.kind]
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var weapon: Transform3D = held.affine_inverse() * HeldWeapon.of(retarget)
	var guard: Vector3 = way_of(retarget)
	var posed: Array[Quaternion] = rest.read(rig)
	var hips: Vector3 = rig.at("Hips")
	var frame: Transform3D = told.get("frame", Transform3D.IDENTITY)
	if thrown:
		_thrown(keys, retarget, joints, frame, t, floor_at, weapon, rest)
	else:
		_thrower(keys, retarget, frame, t, floor_at, weapon, guard, rest)
	var taken: float = smoothstep(0.0, TAKE, t)
	if not thrown:
		taken *= 1.0 - smoothstep(RECOVER, GUARDED, t)
	if taken < 1.0:
		var bent: Array[Quaternion] = rest.read(rig)
		var at: Vector3 = rig.at("Hips")
		rest.blend(rig, posed, bent, taken)
		rig.place("Hips", hips.lerp(at, smoothstep(0.0, 1.0, taken)))
	# The weapon goes with the hand, once nothing moves the body again.
	var carried := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	carried *= weapon
	if not thrown and keys.WEAPON == "pole":
		var held_by: float = taken * smoothstep(0.0, 4.0, t) * (1.0 - smoothstep(Keys.END, GUARDED, t))
		carried.origin += carried.basis.y * GRIPS * held_by
	HeldWeapon.carry(retarget, carried)
	return t <= Keys.END


# The way the weapon runs: a sword along z from its hand, a staff along -y. See
# lie_rest.laid.
static func way_of(retarget: RefCounted) -> Vector3:
	var held: Transform3D = HeldWeapon.of(retarget)
	return -held.basis.y if retarget.has_method("grow") else held.basis.z


# The thrown one's body: upright basis turned over forward, its hips on their way.
static func _body(keys: GDScript, t: float) -> Basis:
	return Basis(Vector3.UP, PI) * Basis(Vector3.BACK, -deg_to_rad(Keys.at(keys.THROWN, "turn", t)))


# A point of the thrown one's upper body in the throw's frame, bent with his back.
static func _on_thrown(keys: GDScript, t: float, point: Vector3) -> Vector3:
	var bend := Basis(Vector3.BACK, -deg_to_rad(float(Keys.at(keys.THROWN, "bend", t)) * 0.7))
	return (Keys.at(keys.THROWN, "hips", t) as Vector3) + _body(keys, t) * (bend * point)


static func _thrown(keys: GDScript, retarget: RefCounted, joints: Dictionary, frame: Transform3D, t: float,
		floor_at: float, weapon: Transform3D, rest: RefCounted) -> void:
	var rig: Rig = retarget.rig
	var landing: float = smoothstep(Keys.TOSS + 14.0, Keys.END, t)
	var lie := Vector3(LIE.x, floor_at + LIE.y, LIE.z)
	var over := Basis(Vector3.BACK, -deg_to_rad(Keys.at(keys.THROWN, "turn", t)))
	var basis: Basis = frame.basis * _body(keys, t)
	# By the end he lies as the rules have him, however far that is.
	basis = basis.orthonormalized().slerp(over, landing)
	var on_way: Vector3 = frame * (Keys.at(keys.THROWN, "hips", minf(t, Keys.END)) as Vector3)
	var hips: Vector3 = on_way.lerp(lie, landing) if t < Keys.END else lie
	rig.place("Hips", hips)
	rig.turn("Hips", basis)
	var bend: float = deg_to_rad(Keys.at(keys.THROWN, "bend", t))
	var side: float = deg_to_rad(Keys.at(keys.THROWN, "side", t))
	var trunk: Array[String] = ["Spine", "Chest", "UpperChest"]
	for i: int in 3:
		rig.turn(trunk[i], basis * Basis(Vector3.RIGHT, -side * BEND[i])
				* Basis(Vector3.BACK, -bend * BEND[i]))
	var neck: float = deg_to_rad(Keys.at(keys.THROWN, "neck", t))
	rig.turn("Neck", rig.turned("UpperChest") * Basis(Vector3.BACK, -neck * 0.5))
	rig.turn("Head", rig.turned("UpperChest")
			* Basis(Vector3.UP, deg_to_rad(Keys.at(keys.THROWN, "look", t)))
			* Basis(Vector3.BACK, -neck))
	var plant: float = Keys.at(keys.THROWN, "plant", t)
	for leg: Array in [["Left", "footL", keys.STOOD[0]], ["Right", "footR", keys.STOOD[1]]]:
		var foot: Vector3 = hips + basis * (Keys.at(keys.THROWN, leg[1], t) as Vector3)
		# Drawn up and in, he comes on to the balls of his feet, his knees still soft.
		var up: Vector3 = Keys.at(keys.THROWN, "hips", t)
		var heel: float = smoothstep(3.0, 9.0, t)
		var stood: Vector3 = (leg[2] as Vector3) + Vector3(minf(up.x - 0.62, 0.0), keys.HEEL * heel, 0.0)
		foot = foot.lerp(frame * stood, plant)
		var out: float = -0.3 if leg[0] == "Left" else 0.3
		_leg(rig, leg[0], foot, basis * Vector3(1.0, 0.0, out), floor_at)
		# On the floor he is on the balls of his feet, toes down.
		var flat: Basis = frame.basis * Basis(Vector3.UP, PI) * Basis(Vector3.BACK, -9.0 * keys.HEEL * heel)
		rig.turn(leg[0] + "Foot", basis.slerp(flat, plant).orthonormalized())
	var grip: Vector3 = (frame.basis * (Keys.at(keys.THROWN, "weapon", t) as Vector3)).normalized()
	for hand: Array in [["Left", "handL", -1.0], ["Right", "handR", 1.0]]:
		var target: Vector3 = hips + basis * (Keys.at(keys.THROWN, hand[1], t) as Vector3)
		target.y = maxf(target.y, floor_at + Crumple.HAND_UP)
		var pole: Vector3 = rig.turned("UpperChest") * Vector3(-0.5, -0.5, hand[2])
		_arm(rig, hand[0], target, pole)
	# The weapon stays in his right hand, out to that side.
	rig.turn("RightHand", (rest.laid(grip, retarget.has_method("grow")) as Basis) * weapon.basis.inverse())
	retarget.arms.close("Right", 1.0)
	retarget.arms.close("Left", 0.3)
	if t > Keys.TOSS + 6.0:
		LieClear.limbs(rig, floor_at, true, Crumple.THICK_UP, rig.rest("LeftFoot").y)
	var clear: float = 0.0
	for bone: String in ["Head", "UpperChest", "Hips"]:
		clear = maxf(clear, floor_at + 0.13 - rig.at(bone).y)
	rig.place("Hips", rig.at("Hips") + Vector3.UP * clear)
	Crumple._wag(rig, joints, smoothstep(0.0, TAKE, t), 1.0)


static func _thrower(keys: GDScript, retarget: RefCounted, frame: Transform3D, t: float, floor_at: float,
		weapon: Transform3D, guard: Vector3, rest: RefCounted) -> void:
	var rig: Rig = retarget.rig
	var yaw := func(name: String) -> Basis:
		return frame.basis * Basis(Vector3.UP, deg_to_rad(Keys.at(keys.THROWER, name, t)))
	var low: Basis = yaw.call("face")
	var high: Basis = yaw.call("chest")
	var bend: float = deg_to_rad(Keys.at(keys.THROWER, "bend", t))
	var hips: Vector3 = frame * (Keys.at(keys.THROWER, "hips", t) as Vector3)
	rig.place("Hips", hips)
	rig.turn("Hips", low * Basis(Vector3.BACK, -bend * 0.25))
	var trunk: Array[String] = ["Spine", "Chest", "UpperChest"]
	var from: Quaternion = low.get_rotation_quaternion()
	for i: int in 3:
		var turn := Basis(from.slerp(high.get_rotation_quaternion(), TURN[i]))
		rig.turn(trunk[i], turn * Basis(Vector3.BACK, -bend * (0.25 + 0.75 * BEND[i])))
	# His eyes follow the one he throws, as far as his neck goes.
	var seen: Vector3 = frame * _on_thrown(keys, t, Vector3(0.05, 0.45, 0.0)) - rig.at("Neck")
	var local: Vector3 = high.inverse() * seen
	var turned: float = clampf(atan2(-local.z, maxf(local.x, 0.05)), -1.1, 1.1)
	var down: float = clampf(atan2(-local.y, Vector2(local.x, local.z).length()), -0.4, 0.9)
	# While the two heads pass, his chin goes down and his neck leans away.
	var close: float = smoothstep(keys.CLOSE.x, keys.CLOSE.y, t) \
			* (1.0 - smoothstep(keys.CLOSE.z, keys.CLOSE.w, t))
	var eyes: Basis = high * Basis(Vector3.UP, turned) * Basis(Vector3.BACK, -down - 0.18 * close)
	var neck := Basis(rig.turned("UpperChest").get_rotation_quaternion().slerp(
			eyes.get_rotation_quaternion(), 0.5))
	var off: Vector3 = rig.at("Head") - frame * _on_thrown(keys, t, Vector3(0.05, 0.55, 0.0))
	var aside: Vector3 = Vector3.UP.cross(off * Vector3(1.0, 0.0, 1.0))
	if aside.length() > 0.001:
		neck = Basis(aside.normalized(), 0.65 * close) * neck
	rig.turn("Neck", neck)
	rig.turn("Head", eyes)
	for side: String in ["Left", "Right"]:
		var short: String = side.left(1)
		var out: float = -1.0 if side == "Left" else 1.0
		var foot: Vector3 = frame * (Keys.at(keys.THROWER, "foot" + short, t) as Vector3)
		_leg(rig, side, foot, low * Vector3(1.0, 0.0, 0.25 * out), floor_at)
		rig.turn(side + "Foot", low * Basis(Vector3.UP, -0.2 * out))
	for hand: Array in keys.HOLDS:
		var short: String = (hand[0] as String).left(1)
		var own: Vector3 = hips + high * (Keys.at(keys.THROWER, "hand" + short, t) as Vector3)
		var on: Vector3 = frame * _on_thrown(keys, t, hand[2]) + high * (hand[3] as Vector3)
		var target: Vector3 = own.lerp(on, Keys.at(keys.THROWER, "grip" + short, t))
		_arm(rig, hand[0], target, high * Vector3(-0.3, -0.8, float(hand[1])))
	if keys.WEAPON == "pole":
		_pole(keys, retarget, frame, t, weapon, guard, rest)
	else:
		var aim: Vector3 = (high * (Keys.at(keys.THROWER, "blade", t) as Vector3)).normalized() \
				if keys.WEAPON == "blade" else _sword_back(keys, rig, frame, t, high)
		var by_way: Vector3 = (high * Vector3(0.1, -0.75, 0.65)).normalized()
		var part: float = smoothstep(0.0, 4.0, t)
		var way: Vector3 = guard.slerp(by_way, part * 2.0) if part < 0.5 \
				else by_way.slerp(aim, part * 2.0 - 1.0)
		# From there it rises to guard in one arc.
		way = way.slerp(guard, smoothstep(Keys.END, GUARDED, t)).normalized()
		rig.turn("RightHand",
				(rest.laid(way, retarget.has_method("grow")) as Basis) * weapon.basis.inverse())
	retarget.arms.close("Right", 1.0)
	retarget.arms.close("Left", 1.0)


# Itsuki's sword in his back throw: it turns back past his forearm, pointing away
# from the other's trunk, by way of down and out, and ends low to his side.
static func _sword_back(keys: GDScript, rig: Rig, frame: Transform3D, t: float,
		high: Basis) -> Vector3:
	var fore: Vector3 = (rig.at("RightLowerArm") - rig.at("RightHand")).normalized()
	var away: Vector3 = (rig.at("RightHand")
			- frame * _on_thrown(keys, t, Vector3(0.0, 0.25, 0.0))).normalized()
	var back: Vector3 = (away + fore * 0.4 + high * Vector3(0.0, -0.2, 0.3)).normalized()
	# Clear of both their legs while he loads.
	var loading: float = smoothstep(6.0, 9.0, t) * (1.0 - smoothstep(14.0, 17.0, t))
	back = (back + high * Vector3(0.0, 0.0, 0.33) * loading).normalized()
	# Once the other is over, simply out to his own right and behind.
	back = back.slerp((high * Vector3(-0.35, -0.3, 0.9)).normalized(), smoothstep(13.0, 16.0, t))
	return back.slerp((high * Vector3(-0.15, -0.55, 0.82)).normalized(), smoothstep(22.0, 27.0, t))


# A staff in both hands, its middle and the way it runs from the tables.
static func _pole(keys: GDScript, retarget: RefCounted, frame: Transform3D, t: float,
		weapon: Transform3D, guard: Vector3, rest: RefCounted) -> void:
	var rig: Rig = retarget.rig
	var part: float = smoothstep(0.0, 4.0, t) * (1.0 - smoothstep(Keys.END, GUARDED, t))
	var middle: Vector3 = frame * (Keys.at(keys.THROWER, "pole", t) as Vector3)
	var along: Vector3 = (frame.basis * (Keys.at(keys.THROWER, "axis", t) as Vector3)).normalized()
	along = guard.slerp(along, part).normalized()
	var high: Basis = rig.turned("UpperChest")
	for hand: Array in [["Left", -1.0], ["Right", 1.0]]:
		var side: String = hand[0]
		var own: Vector3 = rig.at(side + "Hand")
		var reach: Vector3 = middle + along * GRIPS * float(hand[1])
		_arm(rig, side, own.lerp(reach, part), high * Vector3(-0.3, -0.8, float(hand[1])))
	rig.turn("RightHand", (rest.laid(along, true) as Basis) * weapon.basis.inverse())


static func _leg(rig: Rig, side: String, foot: Vector3, knee: Vector3, floor_at: float) -> void:
	foot.y = maxf(foot.y, floor_at + rig.rest(side + "Foot").y)
	rig.reach(side + "UpperLeg", side + "LowerLeg", side + "Foot", foot, knee, Vector3.RIGHT)


# The palm, near enough, at a point.
static func _arm(rig: Rig, side: String, target: Vector3, pole: Vector3) -> void:
	rig.turn(side + "Shoulder", rig.turned("UpperChest"))
	rig.turn(side + "UpperArm", rig.turned(side + "Shoulder"))
	var socket: float = rig.rest("Weapon" + side.left(1)).distance_to(rig.rest(side + "Hand"))
	var wrist: Vector3 = target + (rig.at(side + "UpperArm") - target).normalized() * socket
	rig.reach(side + "UpperArm", side + "LowerArm", side + "Hand", wrist, pole, Vector3.LEFT)
	rig.turn(side + "Hand", rig.turned(side + "LowerArm").orthonormalized())
