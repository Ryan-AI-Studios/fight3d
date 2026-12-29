# A launched fighter turns over backward as he flies: bowed at the hit, folding
# into a loose curl at the top, opening to come down on back and shoulders. The
# rules fly his middle; everything here turns about it. How far round he is
# comes from where he is in the flight, so it is read from the state alone.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Crumple := preload("res://view/model/crumple.gd")
const Reactions := preload("res://sim/reactions.gd")

## His middle, and what he turns about, in hip heights.
const PIVOT := Vector3(0.0, 1.0, 0.0)
## How far the middle comes down as he lands, from this far through the flight.
const SINK: float = 0.75
const LANDING: float = 0.72
## Ticks the hit takes to bend him.
const TAKE: float = 3.0
## Ticks of lying that begin from the landing shape.
const TOUCHED: int = 12
## The staff fighter curls tighter and goes further round.
const TIGHTER: float = 1.25
const FURTHER: float = 12.0

## The shapes, upright, as crumple_keys.gd has them: x ahead, z to his right.
const BOW: Dictionary = {"hips": Vector3(0.08, 0.98, 0.0), "pitch": -30.0, "neck": -22.0,
		"yaw": 0.0, "toes": 30.0, "footL": Vector3(0.05, 0.16, -0.18), "footR": Vector3(-0.14, 0.2, 0.18),
		"kneeL": Vector3(0.45, 0.55, -0.22), "kneeR": Vector3(0.35, 0.55, 0.22),
		"handL": Vector3(0.14, 0.82, -0.42), "handR": Vector3(0.1, 0.82, 0.42),
		"staff": Vector3(0.6, -0.7, 0.35)}
const TRAIL: Dictionary = {"hips": Vector3(0.0, 0.98, 0.0), "pitch": -8.0, "neck": -10.0,
		"yaw": 0.0, "toes": 25.0, "footL": Vector3(0.36, 0.22, -0.18), "footR": Vector3(0.12, 0.12, 0.2),
		"kneeL": Vector3(0.6, 0.65, -0.22), "kneeR": Vector3(0.5, 0.55, 0.22),
		"handL": Vector3(0.52, 1.2, -0.36), "handR": Vector3(0.5, 1.05, 0.38),
		"staff": Vector3(0.95, 0.15, 0.25)}
const CURL: Dictionary = {"hips": Vector3(-0.04, 0.98, 0.0), "pitch": 38.0, "neck": 12.0,
		"yaw": 0.0, "toes": 20.0, "footL": Vector3(0.36, 0.62, -0.17), "footR": Vector3(0.24, 0.5, 0.19),
		"kneeL": Vector3(0.65, 1.15, -0.26), "kneeR": Vector3(0.62, 1.0, 0.28),
		"handL": Vector3(0.5, 1.05, -0.34), "handR": Vector3(0.45, 0.95, 0.38),
		"staff": Vector3(0.8, 0.45, 0.4)}
const OPEN: Dictionary = {"hips": Vector3(0.0, 0.98, 0.0), "pitch": 8.0, "neck": 22.0,
		"yaw": 0.0, "toes": 25.0, "footL": Vector3(0.34, 0.32, -0.19), "footR": Vector3(0.14, 0.14, 0.22),
		"kneeL": Vector3(0.62, 0.72, -0.24), "kneeR": Vector3(0.45, 0.55, 0.26),
		"handL": Vector3(-0.12, 0.95, -0.6), "handR": Vector3(0.35, 1.12, 0.42),
		"staff": Vector3(0.6, 0.5, 0.62)}
const LAND: Dictionary = {"hips": Vector3(0.0, 0.98, 0.0), "pitch": 6.0, "neck": 24.0,
		"yaw": 0.0, "toes": 20.0, "footL": Vector3(0.42, 0.42, -0.2), "footR": Vector3(0.25, 0.24, 0.23),
		"kneeL": Vector3(0.65, 0.78, -0.25), "kneeR": Vector3(0.5, 0.6, 0.27),
		"handL": Vector3(0.02, 0.9, -0.55), "handR": Vector3(0.12, 0.85, 0.55),
		"staff": Vector3(0.35, -0.2, 0.9)}
## Struck again in the air: folded round the blow.
const FOLD: Dictionary = {"hips": Vector3(-0.16, 0.98, 0.0), "pitch": 68.0, "neck": 8.0,
		"yaw": 16.0, "toes": 20.0, "footL": Vector3(0.5, 0.38, -0.18), "footR": Vector3(0.36, 0.25, 0.2),
		"kneeL": Vector3(0.62, 0.82, -0.24), "kneeR": Vector3(0.55, 0.65, 0.26),
		"handL": Vector3(0.66, 1.2, -0.28), "handR": Vector3(0.62, 1.1, 0.34),
		"staff": Vector3(0.9, 0.1, -0.3)}

## [how far through, degrees turned over backward, shape], from the launch and
## from a hit in the air.
const FLIGHT: Array = [[0.0, 8.0, BOW], [0.1, 18.0, BOW], [0.27, 36.0, TRAIL],
		[0.5, 76.0, CURL], [0.66, 102.0, CURL], [0.84, 116.0, OPEN], [1.0, 96.0, LAND]]
const AGAIN: Array = [[0.0, 46.0, FOLD], [0.14, 52.0, FOLD], [0.36, 74.0, CURL],
		[0.7, 112.0, OPEN], [1.0, 96.0, LAND]]


## Poses the rig for a launched fighter and says so. On the first ticks of lying
## after a flight it leaves the landing shape for the rest to be eased from, and
## says false.
static func apply(retarget: RefCounted, joints: Dictionary, fighter: Dictionary,
		rest: RefCounted) -> bool:
	if fighter.is_empty():
		return false
	var flying: bool = fighter.action == Reactions.LAUNCHED
	var landed: bool = fighter.action == Reactions.LIE and int(fighter.action_tick) < TOUCHED \
			and int(fighter.down_by) in [Reactions.LAUNCH, Reactions.AIR]
	if not flying and not landed:
		return false
	var rig: Rig = retarget.rig
	var through: float = 1.0
	var again: bool = flying and int(fighter.air_hits) > 0
	if flying:
		through = _through(fighter, again)
	var staff: bool = retarget.has_method("grow")
	var key: Dictionary = _shape(AGAIN if again else FLIGHT, through, staff)
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var weapon: Transform3D = held.affine_inverse() * rest.weapon_of(retarget)
	var posed: Array[Quaternion] = rest.read(rig)
	var hips: Vector3 = rig.at("Hips")
	var carried: Transform3D = Crumple._pose(rig, key, rig.rest("Hips").y, 0.0, weapon,
			staff, rest, 0.0, 0.0)
	var taken: float = 1.0 if again or landed \
			else clampf(float(fighter.action_tick) / TAKE, 0.0, 1.0)
	if taken < 1.0:
		var bent: Array[Quaternion] = rest.read(rig)
		var at: Vector3 = rig.at("Hips")
		rest.blend(rig, posed, bent, taken)
		rig.place("Hips", hips.lerp(at, smoothstep(0.0, 1.0, taken)))
		carried = Transform3D(rig.turned("RightHand"), rig.at("WeaponR")) * weapon
	rest.carry(retarget, carried)
	Crumple._wag(rig, joints, taken, 1.0)
	return flying


# How far through the flight, from 0 to 1. From the launch, the speed up or down
# against what it will land with; after a hit in the air, the time since it
# against the time left.
static func _through(fighter: Dictionary, again: bool) -> float:
	var up: float = fighter.rise
	var pull: float = maxf(float(fighter.gravity), 1.0)
	var falls: float = sqrt(up * up + 2.0 * pull * maxf(float(fighter.y), 0.0))
	if again:
		var left: float = (up + falls) / pull
		var since: float = fighter.action_tick
		return clampf(since / maxf(since + left, 1.0), 0.0, 1.0)
	return clampf((1.0 - up / maxf(falls, 1.0)) * 0.5, 0.0, 1.0)


# The shape this far through, turned over about his middle.
static func _shape(track: Array, through: float, staff: bool) -> Dictionary:
	var next: int = 1
	while next < track.size() - 1 and float(track[next][0]) < through:
		next += 1
	var from: Array = track[next - 1]
	var to: Array = track[next]
	var part: float = clampf((through - float(from[0])) / (float(to[0]) - float(from[0])), 0.0, 1.0)
	var turn: float = lerpf(from[1], to[1], part)
	var curled: float = 0.0
	if staff:
		curled = sin(PI * through)
		turn += FURTHER * curled
	var key: Dictionary = {"roll": 0.0, "airborne": true}
	for name: String in (from[2] as Dictionary):
		key[name] = lerp((from[2] as Dictionary)[name], (to[2] as Dictionary)[name],
				smoothstep(0.0, 1.0, part))
	if float(key.pitch) > 0.0:
		key.pitch = float(key.pitch) * lerpf(1.0, TIGHTER, curled)
	var back := Basis(Vector3.BACK, deg_to_rad(turn))
	var down: float = SINK * smoothstep(LANDING, 1.0, through)
	for name: String in ["hips", "footL", "footR", "kneeL", "kneeR", "handL", "handR"]:
		key[name] = back * ((key[name] as Vector3) - PIVOT) + PIVOT + Vector3.DOWN * down
	key.staff = back * (key.staff as Vector3)
	key.pitch = float(key.pitch) - turn
	return key
