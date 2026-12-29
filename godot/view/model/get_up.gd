# The swordsman getting up from his back: he tucks and rounds his back to sit,
# pushes off the hand behind him onto a foot drawn in to the seat, comes over it
# onto the other knee, chest first, and stands into the guard, the sword last.
# The staff has his own way up. A pure picture of the tick, so a rewind draws
# the same.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Crumple := preload("res://view/model/crumple.gd")
const Keys := preload("res://view/model/crumple_keys.gd")
const LieClear := preload("res://view/model/lie_clear.gd")
const HeldWeapon := preload("res://view/model/held_weapon.gd")
const Join := preload("res://view/model/join.gd")

## Ticks in which the rest he lay in gives way.
const TAKE: float = 2.0
## Where the left palm takes the sword, in the weapon's space, and the ticks in
## which it goes there.
const PALM := Vector3(0.0, 0.0, -0.135)
const TAKES := Vector2(11.0, 14.0)
## His wrists stay this far above the floor, in metres.
const HAND_UP: float = 0.07

# As in crumple_keys, but seat is how far the hips and all above them lean
# forward and pitch how far the back curls on top of that. The first is the rest
# on the back. A foot or hand with the same place in two keys is planted.
const KEYS: Array[Dictionary] = [
	{"t": 0.0, "hips": Vector3(-0.27, 0.12, 0.0), "seat": -90.0, "pitch": 0.0, "roll": 0.0, "yaw": 0.0,
			"neck": 0.0, "toes": 10.0, "footL": Vector3(0.3, 0.09, -0.14), "kneeL": Vector3(0.1, 0.55, -0.14),
			"footR": Vector3(0.62, 0.07, 0.15), "kneeR": Vector3(0.2, 0.3, 0.14),
			"handL": Vector3(-0.4, 0.06, -0.48), "handR": Vector3(-0.41, 0.06, 0.25),
			"staff": Vector3(1.0, 0.0, 0.12)},
	# Sitting, knees up, chin in; the free hand comes down behind the hip.
	{"t": 5.0, "hips": Vector3(-0.27, 0.14, 0.0), "seat": -28.0, "pitch": 55.0, "roll": 0.0, "yaw": -8.0,
			"neck": 12.0, "toes": 10.0, "footL": Vector3(0.06, 0.09, -0.13), "kneeL": Vector3(0.05, 0.6, -0.16),
			"footR": Vector3(-0.05, 0.09, 0.45), "kneeR": Vector3(0.25, 0.2, 0.6),
			"handL": Vector3(-0.5, 0.06, -0.28), "handR": Vector3(-0.02, 0.36, 0.42),
			"staff": Vector3(1.0, -0.05, 0.25)},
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
			"handL": Vector3(-0.12, 0.42, -0.34), "handR": Vector3(0.15, 0.55, 0.35),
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


## Poses the whole model and its weapon and says so. tick is the action tick with
## the part of one; rest is the LieRest whose helpers it shares.
static func apply(retarget: RefCounted, joints: Dictionary, fighter: Dictionary, tick: float,
		floor_at: float, rest: RefCounted) -> bool:
	if retarget.has_method("grow") or String(fighter.get("action", "")) != "rise":
		return false
	var rig: Rig = retarget.rig
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var weapon: Transform3D = held.affine_inverse() * HeldWeapon.of(retarget)
	var high: float = rig.rest("Hips").y
	var key: Dictionary = of(clampf(tick, 0.0, KEYS.back().t))
	for name: String in key:
		if key[name] is Vector3 and name != "staff":
			key[name] /= high
	# blend() eases it, and so does the line for the hips: it goes evenly here.
	var part: float = clampf(tick / TAKE, 0.0, 1.0)
	var under := Vector3(KEYS[0].hips.x, floor_at, 0.0)
	rest.rest_on(rig, "back", under, Vector3.LEFT, weapon, false)
	var lain: Array[Quaternion] = rest.read(rig)
	var from: Vector3 = rig.at("Hips")
	Crumple._pose(rig, key, high, floor_at, weapon, false, rest, 0.0, HAND_UP, floor_at)
	if part < 1.0:
		var up: Array[Quaternion] = rest.read(rig)
		var at: Vector3 = rig.at("Hips")
		rest.blend(rig, lain, up, part)
		rig.place("Hips", from.lerp(at, smoothstep(0.0, 1.0, part)))
		LieClear.limbs(rig, floor_at, false)
	var socket: Vector3 = rig.at("WeaponR")
	var carried: Transform3D = Transform3D(rig.turned("RightHand"), socket) * weapon
	carried = LieClear.weapon(retarget, carried, socket, joints, floor_at)
	HeldWeapon.carry(retarget, carried)
	var takes: float = smoothstep(TAKES.x, TAKES.y, tick)
	if takes > 0.0:
		var place: Vector3 = carried.affine_inverse() * rig.at("WeaponL")
		Join.grip(retarget, place.lerp(PALM, takes))
	return true


## The key pose at this tick, places in metres. The curve would bulge between
## two equal places, and a planted foot would slide.
static func of(tick: float) -> Dictionary:
	var pose: Dictionary = Keys._curve(KEYS, tick)
	var i: int = 0
	while i < KEYS.size() - 2 and tick >= float(KEYS[i + 1].t):
		i += 1
	for name: String in pose:
		if KEYS[i][name] == KEYS[i + 1][name]:
			pose[name] = KEYS[i][name]
	return pose
