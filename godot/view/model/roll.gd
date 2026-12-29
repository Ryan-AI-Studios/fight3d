# Rolling along the floor after a knockdown, from the back to the back: he draws
# his knees up, arms and weapon in, turns over as one about his own length and
# opens out to lie again. A pure picture of the tick, so a rewind draws the same.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Crumple := preload("res://view/model/crumple.gd")
const HeldWeapon := preload("res://view/model/held_weapon.gd")
const LieClear := preload("res://view/model/lie_clear.gd")
const Intent := preload("res://sim/intent.gd")

## The staff's arms are long: folded on his chest they would sweep round too fast,
## so his hands go on his thighs.
const LONG_L := Vector3(0.05, 0.26, -0.12)
const LONG_R := Vector3(0.05, 0.24, 0.3)
## A roll's ticks in the rules.
const TICKS: float = 16.0
## The ticks in which he draws in, and at the end opens out.
const IN: float = 8.0
const OUT: float = 8.0
## How far each of these reaches round its joint, in metres: he is lifted so that
## none goes in the floor as he turns.
const THICK: Dictionary = {"Hips": 0.12, "UpperChest": 0.13, "Head": 0.11,
		"LeftUpperArm": 0.1, "RightUpperArm": 0.1, "LeftLowerArm": 0.06, "RightLowerArm": 0.06,
		"LeftHand": 0.05, "RightHand": 0.05, "LeftLowerLeg": 0.045, "RightLowerLeg": 0.045,
		"LeftFoot": 0.08, "RightFoot": 0.08}
## The staff's head is bigger, and furred.
const BIG_HEAD: float = 0.17
## The scabbard as modelled, out and back from the sash, and along the leg.
const SHEATH := Vector3(-0.58, -0.81, -0.3)
const ALONG := Vector3(0.0, -0.99, -0.15)
## The chest is this many ticks ahead of the middle of the turn and the hips as
## many behind it, shared up these bones. The sword only: the staff's long arms
## would be flung round with the chest.
const LEADS: float = 1.0
const TWISTS: Array[String] = ["Spine", "Chest", "UpperChest"]
## How far cloth holds to him as he goes over: none would fly up where he ends.
const HELD: float = 0.92
## Curled up on his back, arms before him, as crumple.gd poses it, places in metres from the hips along the floor. The weapon points toward
## his feet, along what he turns about.
const CURL: Dictionary = {"seat": -90.0, "pitch": 12.0, "roll": 0.0, "yaw": 0.0, "neck": 8.0,
		"toes": 10.0, "footL": Vector3(0.74, 0.15, -0.1), "kneeL": Vector3(0.42, 0.26, -0.11),
		"footR": Vector3(0.7, 0.13, 0.1), "kneeR": Vector3(0.4, 0.24, 0.11),
		"handL": Vector3(-0.12, 0.3, -0.04), "handR": Vector3(-0.05, 0.3, 0.17),
		"staff": Vector3(1.0, 0.0, 0.22)}


## How far round he has come at this tick, 0 to 1. Slow to start, while his
## arms come in, and slow to stop.
static func _turned(tick: float) -> float:
	return clampf(lerpf((tick - 1.0) / (TICKS - 2.0), smoothstep(1.0, TICKS - 1.0, tick), 0.65),
			0.0, 1.0)


## Poses the whole model and its weapon and says so. tick is the action tick with
## the part of one; rest is the LieRest whose helpers it shares.
static func apply(retarget: RefCounted, joints: Dictionary, fighter: Dictionary, tick: float,
		floor_at: float, rest: RefCounted) -> bool:
	if String(fighter.get("action", "")) != "roll":
		return false
	var rig: Rig = retarget.rig
	var staff: bool = retarget.has_method("grow")
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var weapon: Transform3D = held.affine_inverse() * HeldWeapon.of(retarget)
	var high: float = rig.rest("Hips").y
	var under := Vector3(rig.at("Hips").x, floor_at, 0.0)
	rest.rest_on(rig, "back", under, Vector3.LEFT, weapon, staff)
	var lain: Array[Quaternion] = rest.read(rig)
	# Some of him rests nearer the floor than he is thick: there it stays so.
	var low: Dictionary = {}
	for bone: String in THICK:
		low[bone] = rig.at(bone).y - floor_at
	var from: Vector3 = rig.at("Hips")
	var spread: Vector3 = rig.at("LeftHand")
	var key: Dictionary = CURL.duplicate()
	key.hips = Vector3(under.x, from.y - floor_at, under.z) / high
	if staff:
		key.handL = LONG_L
		key.handR = LONG_R
	for name: String in ["footL", "footR", "kneeL", "kneeR", "handL", "handR"]:
		key[name] = ((key[name] as Vector3) + Vector3(under.x, 0.0, under.z)) / high
	Crumple._pose(rig, key, high, floor_at, weapon, staff, rest, 0.0, LieClear.WRIST, floor_at)
	# His elbows go before him: stuck out to the sides, he would ride over them.
	if not staff:
		for side: String in ["Left", "Right"]:
			var hand: Basis = rig.turned(side + "Hand")
			rig.reach(side + "UpperArm", side + "LowerArm", side + "Hand", rig.at(side + "Hand"),
					Vector3(0.6, 0.8, 0.2 if side == "Left" else -0.2), Vector3.LEFT)
			rig.turn(side + "Hand", hand)
	# The scabbard lies along the legs, or it would sweep round above him.
	rig.turn("Scabbard", rig.turned("Hips") * Basis(Quaternion(SHEATH.normalized(),
			ALONG.normalized())))
	var curled: Array[Quaternion] = rest.read(rig)
	var at: Vector3 = rig.at("Hips")
	var folded: Vector3 = rig.at("LeftHand")
	# blend() eases it, so it goes evenly here.
	var part: float = clampf(minf(tick / IN, (TICKS - tick) / OUT), 0.0, 1.0)
	rest.blend(rig, lain, curled, part)
	rig.place("Hips", from.lerp(at, smoothstep(0.0, 1.0, part)))
	# The free hand goes straight in: turned bone by bone it swings up over him.
	rig.reach("LeftUpperArm", "LeftLowerArm", "LeftHand", spread.lerp(folded, smoothstep(0.0, 1.0, part)),
			rig.at("LeftLowerArm") - rig.at("LeftUpperArm"), Vector3.LEFT)
	# Toward the side he goes to, as stand_in.gd turns a roll.
	var up: int = int(int(fighter.move) & Intent.UP != 0) - int(int(fighter.move) & Intent.DOWN != 0)
	var side: float = -1.0 if up * int(fighter.up_side) > 0 else 1.0
	var leads: float = 0.0 if staff else LEADS
	var behind: float = _turned(tick - leads)
	var over := Basis(Vector3.RIGHT, TAU * behind * side)
	var pivot: Vector3 = rig.at("Hips")
	rig.turn("Hips", over * rig.turned("Hips"))
	rig.place("Hips", pivot)
	# The leading shoulder goes down first and the hip follows it round.
	var twist: float = TAU * (_turned(tick + leads) - behind) * side / float(TWISTS.size())
	for bone: String in TWISTS:
		rig.turn(bone, Basis(Vector3.RIGHT, twist) * rig.turned(bone))
	var lift: float = 0.0
	for bone: String in THICK:
		var thick: float = BIG_HEAD if staff and bone == "Head" else THICK[bone]
		if staff and bone == "Hips":
			thick = 0.175
		thick = lerpf(minf(thick, low[bone]), thick, part)
		lift = maxf(lift, floor_at + thick - rig.at(bone).y)
	rig.place("Hips", pivot + Vector3.UP * lift)
	var socket: Vector3 = rig.at("WeaponR")
	var carried: Transform3D = Transform3D(rig.turned("RightHand"), socket) * weapon
	HeldWeapon.carry(retarget, LieClear.weapon(retarget, carried, socket, joints, floor_at))
	joints.held = HELD * smoothstep(0.0, IN, tick)
	Crumple._wag(rig, joints, part, 1.0)
	return true
