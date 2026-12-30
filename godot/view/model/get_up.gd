# Getting up from the back. The swordsman tucks and rounds his back to sit,
# pushes off the hand behind him onto a foot drawn in to the seat, comes over it
# onto the other knee, chest first, and stands into the guard, the sword last.
# The staff has his own way up, below. A pure picture of the tick, so a rewind
# draws the same.
extends RefCounted

const Hold := preload("res://view/model/get_up_hold.gd")
const Rig := preload("res://view/model/rig.gd")
const Crumple := preload("res://view/model/crumple.gd")
const Keys := preload("res://view/model/crumple_keys.gd")
const LieClear := preload("res://view/model/lie_clear.gd")
const HeldWeapon := preload("res://view/model/held_weapon.gd")
const Join := preload("res://view/model/join.gd")
const SpringKeys := preload("res://view/model/spring_keys.gd")

## Ticks in which the rest he lay in gives way.
const TAKE: float = 2.0
## Where the left palm takes the sword, in the weapon's space, and the ticks in
## which it goes there.
const PALM := Vector3(0.0, 0.0, -0.135)
const TAKES := Vector2(11.0, 14.0)
## The spring's: the get-up's tick of the squat and the spring's own, how much
## of the time it takes to unfold, when the staff's end comes down and when the
## left hand takes the hilt. cloth is held to him this much in the turn over.
const SQUAT := Vector2(9.0, 16.0)
const UNFOLDS: float = 0.8
const HELD: float = 0.6
const SPRING_PLANTS := Vector2(13.5, 16.0)
const SPRING_TAKES := Vector2(17.0, 20.0)
## The ticks between which the back leaves the floor, and where the shoulders
## lie until then.
const DOWN := Vector2(10.0, 12.5)
const STAFF_DOWN := Vector2(5.0, 7.0)
## A spring leaves the floor over these ticks: it has no join to ease it.
const SPRING_TAKE: float = 3.0
## The ticks over which the scabbard's end is tipped up as he lands, and how far.
const TILTS := Vector2(12.0, 16.0)
const TILT: float = -42.0
const SPRING_FREED := Vector2(16.0, 20.0)
## How many ticks the far end of the tail is behind its root.
const TAIL_LATE: float = 1.5
## The free palm of the sword's get-up: opening over the first two ticks, shut
## again over the last two.
const PALMS := Vector4(1.0, 3.0, 8.0, 10.0)
## The ticks over which the staff's way up ends in the standing pose.
const STANDS := Vector2(10.0, 14.0)
const SPRING_STANDS := Vector2(15.0, 20.0)
## His wrists stay this far above the floor, in metres.
const HAND_UP: float = 0.07
## The ticks in which the staff's end comes to the floor and leaves it, the hand
## sliding along it: held by the middle it would not reach, or go under.
const PLANTS := Vector2(3.0, 6.0)
const PICKS: float = 6.0  # Ticks of the hand's first slide to the staff's end.
const LIFTS := Vector2(10.0, 13.5)
## His free hand stays where it carried until the first of these and is back at
## the second.
const FREED := Vector2(8.0, 13.0)
## The ticks in which that hand turns palm down and lifts off again, and how far
## its fingers spread, in degrees about straight up.
const PRESSES := Vector2(3.0, 6.0)
const UNPRESSES := Vector2(10.0, 12.0)

# As in crumple_keys, but seat is how far the hips and all above them lean
# forward and pitch how far the back curls on top of that. The first is the rest
# on the back. A foot or hand with the same place in two keys is planted.
const KEYS: Array[Dictionary] = [
	{"t": 0.0, "hips": Vector3(-0.27, 0.12, 0.0), "seat": -90.0, "pitch": 0.0, "roll": 0.0, "yaw": 0.0,
			"neck": 0.0, "toes": 10.0, "footL": Vector3(0.3, 0.09, -0.14), "kneeL": Vector3(0.1, 0.55, -0.14),
			"footR": Vector3(0.62, 0.07, 0.15), "kneeR": Vector3(0.2, 0.3, 0.14),
			"handL": Vector3(-0.4, 0.06, -0.48), "handR": Vector3(-0.41, 0.06, 0.25),
			"staff": Vector3(1.0, 0.0, 0.12)},
	# The free hand is down behind the hip before he is half up.
	{"t": 3.0, "hips": Vector3(-0.27, 0.13, 0.0), "seat": -62.0, "pitch": 40.0, "roll": 0.0, "yaw": -4.0,
			"neck": 12.0, "toes": 10.0, "footL": Vector3(0.15, 0.09, -0.13), "kneeL": Vector3(0.07, 0.58, -0.15),
			"footR": Vector3(0.2, 0.08, 0.34), "kneeR": Vector3(0.24, 0.24, 0.45),
			"handL": Vector3(-0.5, 0.06, -0.28), "handR": Vector3(-0.15, 0.22, 0.5),
			"staff": Vector3(1.0, -0.03, 0.5)},
	# Sitting, knees up, chin in; it takes his weight.
	{"t": 5.0, "hips": Vector3(-0.27, 0.14, 0.0), "seat": -28.0, "pitch": 55.0, "roll": 0.0, "yaw": -8.0,
			"neck": 12.0, "toes": 10.0, "footL": Vector3(0.06, 0.09, -0.13), "kneeL": Vector3(0.05, 0.6, -0.16),
			"footR": Vector3(-0.05, 0.09, 0.45), "kneeR": Vector3(0.25, 0.2, 0.6),
			"handL": Vector3(-0.5, 0.06, -0.28), "handR": Vector3(-0.02, 0.36, 0.52),
			"staff": Vector3(1.0, -0.05, 0.45)},
	# It pushes; the seat leaves the floor and the other leg folds under him.
	{"t": 7.0, "hips": Vector3(-0.2, 0.3, 0.0), "seat": 0.0, "pitch": 45.0, "roll": 0.0, "yaw": -10.0,
			"neck": 0.0, "toes": 12.0, "footL": Vector3(0.06, 0.09, -0.13), "kneeL": Vector3(0.35, 0.55, -0.2),
			"footR": Vector3(-0.42, 0.1, 0.36), "kneeR": Vector3(0.1, 0.08, 0.55),
			"handL": Vector3(-0.5, 0.06, -0.28), "handR": Vector3(0.05, 0.4, 0.42),
			"staff": Vector3(1.0, -0.05, 0.25)},
	# On one knee, chest forward over the other.
	{"t": 9.0, "hips": Vector3(-0.12, 0.47, 0.0), "seat": 12.0, "pitch": 32.0, "roll": 0.0, "yaw": -4.0,
			"neck": -32.0, "toes": 12.0, "footL": Vector3(0.06, 0.09, -0.13), "kneeL": Vector3(0.45, 0.55, -0.18),
			"footR": Vector3(-0.5, 0.12, 0.2), "kneeR": Vector3(0.15, 0.0, 0.3),
			"handL": Vector3(-0.3, 0.24, -0.32), "handR": Vector3(0.15, 0.55, 0.35),
			"staff": Vector3(1.0, 0.05, 0.2)},
	# Up over the front foot, the back one drawn in.
	{"t": 11.5, "hips": Vector3(-0.03, 0.74, 0.0), "seat": 8.0, "pitch": 18.0, "roll": 0.0, "yaw": 0.0,
			"neck": -22.0, "toes": 14.0, "footL": Vector3(0.06, 0.09, -0.13), "kneeL": Vector3(0.45, 0.6, -0.18),
			"footR": Vector3(-0.22, 0.11, 0.12), "kneeR": Vector3(0.3, 0.4, 0.15),
			"handL": Vector3(0.22, 0.85, -0.12), "handR": Vector3(0.28, 0.82, 0.25),
			"staff": Vector3(1.0, 0.25, 0.05)},
	{"t": 14.0, "hips": Vector3(0.0, 0.93, 0.0), "seat": 0.0, "pitch": 6.0, "roll": 0.0, "yaw": 0.0,
			"neck": -4.0, "toes": 15.0, "footL": Vector3(0.06, 0.09, -0.11), "kneeL": Vector3(0.35, 0.55, -0.14),
			"footR": Vector3(-0.2, 0.09, 0.11), "kneeR": Vector3(0.2, 0.55, 0.14),
			"handL": Vector3(0.25, 0.98, -0.02), "handR": Vector3(0.36, 1.05, 0.08),
			"staff": Vector3(0.85, 0.5, -0.1)},
]

# The staff's: he rocks up off his back into a deep squat, both feet flat and
# his back round, a hand on the floor and the staff's end planted beside him,
# then unfolds with the tail coming up behind as the counterweight. tail is the
# three numbers of monkey/tail.gd.
const STAFF: Array[Dictionary] = [
	{"t": 0.0, "hips": Vector3(-0.194, 0.108, 0.0), "seat": -90.0, "pitch": 0.0, "roll": 0.0, "yaw": 0.0,
			"neck": 0.0, "toes": 10.0, "footL": Vector3(0.216, 0.079, -0.216), "kneeL": Vector3(0.072, 0.504, -0.252),
			"footR": Vector3(0.36, 0.079, 0.216), "kneeR": Vector3(0.144, 0.36, 0.252),
			"handL": Vector3(-0.216, 0.072, -0.432), "handR": Vector3(-0.216, 0.072, 0.36),
			"staff": Vector3(1.0, 0.0, 0.1), "tail": Vector3(-0.6, 0.0, 0.3)},
	{"t": 2.0, "hips": Vector3(-0.194, 0.115, 0.0), "seat": -82.0, "pitch": 34.0, "roll": 0.0, "yaw": 0.0,
			"neck": 40.0, "toes": 14.0, "footL": Vector3(0.26, 0.079, -0.238), "kneeL": Vector3(0.14, 0.53, -0.27),
			"footR": Vector3(0.18, 0.079, 0.238), "kneeR": Vector3(0.18, 0.46, 0.28),
			"handL": Vector3(-0.12, 0.14, -0.42), "handR": Vector3(-0.14, 0.18, 0.37),
			"staff": Vector3(0.87, -0.49, 0.09), "tail": Vector3(-0.5, 0.15, 0.3)},
	{"t": 4.0, "hips": Vector3(-0.194, 0.137, 0.0), "seat": -45.0, "pitch": 55.0, "roll": 0.0, "yaw": 0.0,
			"neck": 15.0, "toes": 20.0, "footL": Vector3(0.302, 0.079, -0.238), "kneeL": Vector3(0.288, 0.54, -0.288),
			"footR": Vector3(-0.058, 0.079, 0.238), "kneeR": Vector3(0.216, 0.54, 0.324),
			"handL": Vector3(0.108, 0.396, -0.324), "handR": Vector3(0.0, 0.396, 0.36),
			"staff": Vector3(0.55, -0.83, 0.06), "tail": Vector3(-0.4, 0.3, 0.3)},
	{"t": 7.0, "hips": Vector3(-0.058, 0.274, 0.0), "seat": 20.0, "pitch": 38.0, "roll": 0.0, "yaw": 0.0,
			"neck": -35.0, "toes": 25.0, "footL": Vector3(0.302, 0.079, -0.238), "kneeL": Vector3(0.432, 0.432, -0.36),
			"footR": Vector3(-0.158, 0.079, 0.238), "kneeR": Vector3(0.288, 0.432, 0.396),
			"handL": Vector3(0.31, 0.06, -0.42), "handR": Vector3(0.2, 0.446, 0.48),
			"staff": Vector3(-0.1, -1.0, -0.12), "tail": Vector3(-0.1, 0.7, 0.3)},
	{"t": 9.0, "hips": Vector3(-0.043, 0.302, 0.0), "seat": 18.0, "pitch": 36.0, "roll": 0.0, "yaw": 0.0,
			"neck": -35.0, "toes": 25.0, "footL": Vector3(0.302, 0.079, -0.238), "kneeL": Vector3(0.432, 0.446, -0.36),
			"footR": Vector3(-0.158, 0.079, 0.238), "kneeR": Vector3(0.288, 0.446, 0.396),
			"handL": Vector3(0.31, 0.06, -0.42), "handR": Vector3(0.2, 0.461, 0.5),
			"staff": Vector3(0.2, -0.95, -0.28), "tail": Vector3(0.0, 0.8, 0.5)},
	{"t": 11.5, "hips": Vector3(-0.029, 0.49, 0.0), "seat": 10.0, "pitch": 22.0, "roll": 0.0, "yaw": 0.0,
			"neck": -20.0, "toes": 20.0, "footL": Vector3(0.302, 0.079, -0.238), "kneeL": Vector3(0.432, 0.432, -0.288),
			"footR": Vector3(-0.274, 0.101, 0.238), "kneeR": Vector3(0.144, 0.36, 0.324),
			"handL": Vector3(0.346, 0.576, -0.086), "handR": Vector3(0.036, 0.59, 0.36),
			"staff": Vector3(0.8, -0.3, -0.52), "tail": Vector3(0.4, 0.5, 1.4)},
	{"t": 14.0, "hips": Vector3(0.02, 0.61, 0.01), "seat": 0.0, "pitch": 10.0, "roll": 0.0, "yaw": 0.0,
			"neck": -4.0, "toes": 15.0, "footL": Vector3(0.302, 0.079, -0.238), "kneeL": Vector3(0.432, 0.396, -0.259),
			"footR": Vector3(-0.302, 0.079, 0.238), "kneeR": Vector3(0.072, 0.36, 0.288),
			"handL": Vector3(0.324, 0.842, -0.065), "handR": Vector3(-0.022, 0.662, 0.202),
			"staff": Vector3(0.77, 0.48, -0.42), "tail": Vector3(-0.3, 0.57, 1.42)},
]


## Poses the whole model and its weapon and says so. tick is the action tick with
## the part of one; rest is the LieRest whose helpers it shares.
static func apply(retarget: RefCounted, joints: Dictionary, fighter: Dictionary, tick: float,
		floor_at: float, rest: RefCounted) -> bool:
	var action: String = fighter.get("action", "")
	if action != "rise" and action != "spring":
		return false
	var spring: bool = action == "spring"
	var staff: bool = retarget.has_method("grow")
	var keys: Array[Dictionary] = _spring(staff) if spring else STAFF if staff else KEYS
	# The spring lands in the squat this much later than the get-up reaches it.
	var late: float = SQUAT.x + (tick - SQUAT.y) / UNFOLDS if spring else tick
	var rig: Rig = retarget.rig
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var weapon: Transform3D = held.affine_inverse() * HeldWeapon.of(retarget)
	var high: float = rig.rest("Hips").y
	# What it would be standing now: where getting up with the staff has to end.
	var stood: Array[Quaternion] = rest.read(rig)
	var stance: Vector3 = rig.at("Hips")
	var claw: Vector3 = rig.at("LeftHand")
	var key: Dictionary = of(clampf(tick, 0.0, keys.back().t), keys)
	# The spring has less time left: its hand comes away over all of it.
	var away: Vector2 = SPRING_FREED if spring else FREED
	if staff and tick > away.x:
		# The curve would take it off the floor early and all at once.
		var free: float = clampf((tick - away.x) / (away.y - away.x), 0.0, 1.0)
		key.handL = (STAFF[4].handL as Vector3).lerp(STAFF.back().handL,
				lerpf(free, smoothstep(0.0, 1.0, free), 0.0 if spring else 0.4))
	for name: String in key:
		if key[name] is Vector3 and name not in ["staff", "tail"]:
			key[name] /= high
	# blend() eases it, and so does the line for the hips: it goes evenly here.
	var part: float = clampf(tick / (SPRING_TAKE if spring else TAKE), 0.0, 1.0)
	var under := Vector3(keys[0].hips.x, floor_at, 0.0)
	rest.rest_on(rig, "back", under, Vector3.LEFT, weapon, staff)
	var lain: Array[Quaternion] = rest.read(rig)
	var from: Vector3 = rig.at("Hips")
	Crumple._pose(rig, key, high, floor_at, weapon, staff, rest, 0.0, HAND_UP, floor_at)
	var down: Vector2 = STAFF_DOWN if staff else DOWN
	var pinned: float = 1.0 - smoothstep(down.x, down.y, tick) if spring else 0.0
	if pinned > 0.0:
		Hold.pin(rig, key, high, floor_at, pinned, not staff)
		Crumple._pose(rig, key, high, floor_at, weapon, staff, rest, 0.0, HAND_UP, floor_at)
	if part < 1.0:
		var up: Array[Quaternion] = rest.read(rig)
		var at: Vector3 = rig.at("Hips")
		rest.blend(rig, lain, up, part)
		rig.place("Hips", from.lerp(at, smoothstep(0.0, 1.0, part)))
		LieClear.limbs(rig, floor_at, false)
	if staff:
		var press: float = smoothstep(PRESSES.x, PRESSES.y, late) \
				* (1.0 - smoothstep(UNPRESSES.x, UNPRESSES.y, late))
		if spring:
			# On the way over, it carries him as well.
			press = maxf(press, smoothstep(2.0, 4.0, tick) * (1.0 - smoothstep(11.0, 13.0, tick)))
		Hold.press(rig, rest, press)
	elif not spring:
		# Open on the floor behind him, pushing, until he is over the front foot.
		Hold.press(rig, rest, smoothstep(PALMS.x, PALMS.y, tick)
				* (1.0 - smoothstep(PALMS.z, PALMS.w, tick)), Vector3.LEFT)
	elif spring:
		# Flat beside his ear while it carries him, fingers to the shoulder.
		Hold.press(rig, rest, smoothstep(2.0, 4.0, tick) * (1.0 - smoothstep(11.0, 13.0, tick)))
	if spring:
		joints.held = HELD * smoothstep(0.0, TAKE * 2.0, tick) \
				* (1.0 - smoothstep(SQUAT.y - TAKE, keys.back().t, tick))
	if spring and not staff and rig.id("Scabbard") >= 0:
		# It would stand on end in the squat: its end comes up with the hips.
		var tip: float = smoothstep(TILTS.x, TILTS.y, tick) * (1.0 - smoothstep(18.0, 20.0, tick))
		rig.turn("Scabbard", Basis(Vector3.BACK, deg_to_rad(TILT * tip)) * rig.turned("Scabbard"))
	var back: Vector2 = SPRING_STANDS if spring else STANDS
	var stands: float = smoothstep(back.x, back.y, tick) if staff else 0.0
	if stands > 0.0:
		var posed: Array[Quaternion] = rest.read(rig)
		var at: Vector3 = rig.at("Hips")
		rest.blend(rig, posed, stood, stands)
		rig.place("Hips", at.lerp(stance, smoothstep(0.0, 1.0, stands)))
		LieClear.limbs(rig, floor_at, false)
		# Turned bone by bone the hand would swing the staff about on the way:
		# it points as the keys have it, which end as the guard holds it.
		var have: Vector3 = (rig.turned("RightHand") * weapon.basis.y).normalized()
		var keyed: Vector3 = -(key.staff as Vector3).normalized()
		if spring and tick > Hold.SPRING_SWINGS.x:
			keyed = -Hold.aim(of(Hold.SPRING_SWINGS.x, keys).staff, keys.back().staff, tick)
		rig.turn("RightHand", Basis(Quaternion(have, keyed)) * rig.turned("RightHand"))
	if staff and spring:
		if tick > SPRING_FREED.x:
			# From beside his foot to the guard in the four ticks there are, evenly.
			var beside: Vector3 = (STAFF[4].handL as Vector3) + Vector3.UP * floor_at
			var turned: Basis = rig.turned("LeftHand")
			rig.reach("LeftUpperArm", "LeftLowerArm", "LeftHand", beside.lerp(claw,
					clampf((tick - SPRING_FREED.x) / (SPRING_FREED.y - SPRING_FREED.x), 0.0, 1.0)),
					rig.at("LeftLowerArm") - rig.at("LeftUpperArm"), Vector3.LEFT)
			rig.turn("LeftHand", turned)
		Hold.elbows(rig)
	var socket: Vector3 = rig.at("WeaponR")
	var carried: Transform3D = Transform3D(rig.turned("RightHand"), socket) * weapon
	if staff:
		var plants: Vector2 = SPRING_PLANTS if spring else PLANTS
		var plant: float = smoothstep(plants.x, plants.y, tick) \
				* (1.0 - smoothstep(LIFTS.x, LIFTS.y, late))
		var clear: float = smoothstep(0.0, TAKE if spring else PICKS, tick) \
				* (1.0 - smoothstep(LIFTS.x, LIFTS.y, late))
		carried = Hold.planted(carried, joints, floor_at, plant, clear)
		carried = Hold.to_guard(carried, rig, tick, spring)
	carried = LieClear.weapon(retarget, carried, socket, joints, floor_at)
	HeldWeapon.carry(retarget, carried)
	var at_hilt: Vector2 = SPRING_TAKES if spring else TAKES
	var takes: float = smoothstep(at_hilt.x, at_hilt.y, tick)
	if staff and joints.has("tail"):
		var wanted: Vector3 = (joints.tail as Vector3).lerp(key.tail, part)
		Crumple._wag(rig, joints, part, 1.0)
		joints.tail = wanted
		# The far end follows the root, a moment behind it.
		var before: Dictionary = of(clampf(tick - TAIL_LATE, 0.0, keys.back().t), keys)
		joints.tail_tip = (joints.tail as Vector3) - (key.tail as Vector3) * part \
				+ (before.tail as Vector3) * part
	elif not staff and takes > 0.0:
		var place: Vector3 = carried.affine_inverse() * rig.at("WeaponL")
		Join.grip(retarget, place.lerp(PALM, takes))
	return true


## The spring's poses; the staff's ends as its get-up does from the squat.
static func _spring(staff: bool) -> Array[Dictionary]:
	if not staff:
		return SpringKeys.SWORD
	var keys: Array[Dictionary] = SpringKeys.STAFF.duplicate()
	for key: Dictionary in STAFF:
		if float(key.t) >= SQUAT.x:
			var later: Dictionary = key.duplicate()
			later.t = SQUAT.y + (float(key.t) - SQUAT.x) * UNFOLDS
			keys.append(later)
	return keys


## The key pose at this tick, places in metres. The curve would bulge between
## two equal places, and a planted foot would slide.
static func of(tick: float, keys: Array[Dictionary]) -> Dictionary:
	var pose: Dictionary = Keys._curve(keys, tick)
	var i: int = 0
	while i < keys.size() - 2 and tick >= float(keys[i + 1].t):
		i += 1
	for name: String in pose:
		if keys[i][name] == keys[i + 1][name]:
			pose[name] = keys[i][name]
	return pose
