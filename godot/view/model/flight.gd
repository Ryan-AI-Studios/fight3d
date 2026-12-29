# A launched fighter turns over backward as he flies: bowed at the hit, curling
# at the top, opening to come down on back and shoulders. The rules fly his
# middle; everything here turns about it. How far round he is comes from
# sim/tumble.gd, so a view built at any tick draws the same. Legs, arms, weapon
# and tail follow late: they are drawn from how he was some ticks ago.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Crumple := preload("res://view/model/crumple.gd")
const Reactions := preload("res://sim/reactions.gd")
const Tumble := preload("res://sim/tumble.gd")

## His middle, and what he turns about, in hip heights.
const PIVOT := Vector3(0.0, 1.0, 0.0)
## How far the middle comes down as he lands, from this low, in the rules' units.
const SINK: float = 0.75
const LOW: float = 7000.0
## Ticks the launch takes to bend him.
const TAKE: float = 3.0
## Ticks of lying that begin from the landing shape.
const TOUCHED: int = 12
## Ticks each part is behind the hips.
const LEFT_LATE: float = 4.0
const RIGHT_LATE: float = 7.0
const ARMS_LATE: float = 5.0
const SCABBARD_LATE: float = 3.0
const TAIL_LATE: float = 9.0
const THIGH: float = 0.47
## What is kept this far above the floor, in metres.
const ABOVE: Dictionary = {"Head": 0.14, "LeftHand": 0.05, "RightHand": 0.05,
		"LeftFoot": 0.08, "RightFoot": 0.08}

## By degrees turned: [turn, bend forward, neck, left hand, right hand]. The
## hands are upright, x ahead and z to his right, the left one's z as given.
const TRUNK: Array = [
		[8.0, -30.0, -22.0, Vector3(0.14, 0.82, -0.42), Vector3(0.1, 0.82, 0.42)],
		[36.0, -10.0, -10.0, Vector3(0.45, 1.15, -0.48), Vector3(0.4, 1.0, 0.5)],
		[76.0, 40.0, 16.0, Vector3(0.3, 1.12, -0.68), Vector3(0.22, 0.95, 0.66)],
		[102.0, 36.0, 16.0, Vector3(0.22, 1.2, -0.7), Vector3(0.18, 0.95, 0.66)],
		[116.0, 8.0, 24.0, Vector3(0.05, 1.15, -0.7), Vector3(0.2, 1.0, 0.6)],
		[150.0, -4.0, 30.0, Vector3(0.3, 1.0, -0.62), Vector3(0.3, 0.9, 0.6)]]
## By degrees turned: [turn, hip, knee]. Knees to the chest at the top; the
## trunk's own bend adds to the hip.
const LEGS: Array = [[8.0, 6.0, 16.0], [36.0, 34.0, 52.0], [66.0, 84.0, 116.0],
		[100.0, 86.0, 118.0], [118.0, 62.0, 80.0], [150.0, 32.0, 50.0]]
## A leg has opened this far by this speed downward.
const OPENED: float = 800.0


## Poses the rig for a launched fighter and says so. On the first ticks of lying
## after a flight it leaves the landing shape for the rest to be eased from, and
## says false. floor_at is the floor's height in the model's space.
static func apply(retarget: RefCounted, joints: Dictionary, fighter: Dictionary, time: float,
		floor_at: float, rest: RefCounted) -> bool:
	if fighter.is_empty():
		return false
	var flying: bool = fighter.action == Reactions.LAUNCHED
	var landed: bool = fighter.action == Reactions.LIE and int(fighter.action_tick) < TOUCHED \
			and int(fighter.down_by) in [Reactions.LAUNCH, Reactions.AIR]
	if not flying and not landed:
		return false
	var rig: Rig = retarget.rig
	var staff: bool = retarget.has_method("grow")
	var since: float = maxf(time, 0.0) if flying else 0.0
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var weapon: Transform3D = held.affine_inverse() * rest.weapon_of(retarget)
	var posed: Array[Quaternion] = rest.read(rig)
	var hips: Vector3 = rig.at("Hips")
	var key: Dictionary = _key(fighter, flying, since, staff)
	var carried: Transform3D = Crumple._pose(rig, key, rig.rest("Hips").y, 0.0, weapon,
			staff, rest, 0.0, 0.0, floor_at)
	var taken: float = 1.0 if landed or int(fighter.air_hits) > 0 \
			else clampf(since / TAKE, 0.0, 1.0)
	if taken < 1.0:
		var bent: Array[Quaternion] = rest.read(rig)
		var at: Vector3 = rig.at("Hips")
		rest.blend(rig, posed, bent, taken)
		rig.place("Hips", hips.lerp(at, smoothstep(0.0, 1.0, taken)))
	var clear: float = 0.0
	for bone: String in ABOVE:
		clear = maxf(clear, floor_at + float(ABOVE[bone]) - rig.at(bone).y)
	rig.place("Hips", rig.at("Hips") + Vector3.UP * clear)
	# The scabbard is the sash's: it goes with the hips, a little behind.
	if rig.id("Scabbard") >= 0 and flying:
		var late: float = _turn(fighter, flying, since - SCABBARD_LATE) \
				- _turn(fighter, flying, since)
		rig.turn("Scabbard", Basis(Vector3.BACK, deg_to_rad(late)) * rig.turned("Scabbard"))
	carried = Transform3D(rig.turned("RightHand"), rig.at("WeaponR")) * weapon
	rest.carry(retarget, carried)
	var before: Variant = joints.get("tail")
	Crumple._wag(rig, joints, taken, 1.0)
	if before != null:
		# A long curve that the turn leaves behind.
		var behind: float = deg_to_rad(_turn(fighter, flying, since)
				- _turn(fighter, flying, since - TAIL_LATE))
		var shape := Vector3(-0.9 + behind, 0.35 + 0.4 * sin(since * 0.12), 1.7 - behind * 0.6)
		joints.tail = (before as Vector3).lerp(shape, taken)
	return flying


# The turn in degrees at this many ticks into the flight.
static func _turn(fighter: Dictionary, flying: bool, since: float) -> float:
	if not flying:
		return Tumble.DROPPED if Tumble.kind(fighter.reeled_by) == Tumble.DOWNWARD \
				and int(fighter.air_hits) > 0 else Tumble.LANDS
	var ago: float = maxf(float(fighter.action_tick) - maxf(since, 0.0), 0.0)
	var whole: int = int(ago)
	return lerpf(Tumble.at(fighter, whole), Tumble.at(fighter, whole + 1), ago - float(whole))


# The row of a table at this turn, each value between its neighbours'.
static func _row(table: Array, turn: float) -> Array:
	var next: int = 1
	while next < table.size() - 1 and float(table[next][0]) < turn:
		next += 1
	var from: Array = table[next - 1]
	var to: Array = table[next]
	var part: float = clampf((turn - float(from[0])) / (float(to[0]) - float(from[0])), 0.0, 1.0)
	var row: Array = []
	for i: int in from.size():
		row.append(lerp(from[i], to[i], part))
	return row


# The shape at this tick, turned over about his middle, as crumple.gd poses one.
static func _key(fighter: Dictionary, flying: bool, since: float, staff: bool) -> Dictionary:
	var turn: float = _turn(fighter, flying, since)
	var late: float = _turn(fighter, flying, since - ARMS_LATE)
	var trunk: Array = _row(TRUNK, turn)
	var hands: Array = _row(TRUNK, late)
	var bend: float = trunk[1]
	var neck: float = trunk[2]
	var twist: float = 0.0
	# A blow in the air folds him round itself, and lets go as he falls.
	var fold: float = 0.0
	var blow: int = Tumble.kind(fighter.reeled_by)
	if flying and int(fighter.air_hits) > 0:
		fold = smoothstep(0.0, 5.0, since) * (1.0 - smoothstep(8.0, 20.0, since))
		if blow == Tumble.DOWNWARD:
			bend = lerpf(bend, -8.0, fold)
			neck = lerpf(neck, 30.0, fold)
		else:
			bend = lerpf(bend, 72.0, fold)
		if blow == Tumble.LEVEL:
			twist = 40.0 * smoothstep(0.0, 8.0, since) * (1.0 - smoothstep(10.0, 24.0, since))
	# Near the floor, coming down, the middle sinks to it.
	var rising: bool = int(fighter.air_hits) == 0 and int(fighter.rise) > 0
	var low: float = 1.0 if not flying else 0.0 if rising \
			else smoothstep(0.0, 1.0, 1.0 - float(fighter.y) / LOW)
	var tight: float = 1.0 if staff else 0.0
	var key: Dictionary = {"roll": 0.0, "airborne": true, "yaw": twist, "toes": 20.0,
			"turn": turn, "pitch": bend + 6.0 * tight * smoothstep(40.0, 76.0, turn),
			"neck": neck, "hips": Vector3(-0.16 * fold, 0.98, 0.0)}
	for side: int in 2:
		var short: String = "L" if side == 0 else "R"
		var out: float = -1.0 if side == 0 else 1.0
		# One leg leads the other all the way; they also open one after the other.
		var legs: Array = _row(LEGS, _turn(fighter, flying,
				since - (LEFT_LATE if side == 0 else RIGHT_LATE)))
		var deep: float = smoothstep(36.0, 70.0, turn)
		var hip: float = float(legs[1]) - out * 13.0 + (10.0 * tight + 14.0 * fold) * deep
		var knee: float = float(legs[2]) - out * 12.0 + (10.0 * tight + 10.0 * fold) * deep
		# Falling, they open again, the leading one first.
		var falling: float = float(fighter.rise) + float(fighter.gravity) \
				* (LEFT_LATE if side == 0 else RIGHT_LATE * 2.0)
		var open: float = smoothstep(0.0, OPENED, -falling) * deep * (1.0 - fold)
		hip = lerpf(hip, 40.0 - out * 13.0, open)
		knee = lerpf(knee, 52.0 - out * 12.0, open)
		hip = lerpf(hip, 68.0 if side == 0 else 44.0, low)
		knee = lerpf(knee, 62.0 if side == 0 else 40.0, low)
		var joint := Vector3(0.0, 0.96, 0.13 * out)
		var bent: Vector3 = joint + _down(hip)
		key["knee" + short] = bent + Vector3(0.1, 0.0, 0.05 * out)
		key["foot" + short] = bent + _down(hip - knee)
		var hand: Vector3 = hands[3 + side]
		key["hand" + short] = hand.lerp(Vector3(0.05, 0.92, 0.58 * out), low)
	var back := Basis(Vector3.BACK, deg_to_rad(turn))
	var trailing := Basis(Vector3.BACK, deg_to_rad(clampf(late, turn - 35.0, turn + 35.0)))
	var spun := Basis(Vector3.UP, deg_to_rad(twist))
	var sunk: Vector3 = Vector3.DOWN * SINK * low
	for name: String in ["hips", "footL", "footR", "kneeL", "kneeR", "handL", "handR"]:
		var over: Basis = trailing if name.begins_with("hand") else back
		key[name] = over * (spun * ((key[name] as Vector3) - PIVOT)) + PIVOT + sunk
	# Out to his side and toward his feet, so it never stands upright.
	key.staff = trailing * spun * Vector3(0.2, -0.6, 0.77).normalized()
	return key


# A thigh's length at this angle forward of straight down.
static func _down(degrees: float) -> Vector3:
	return Vector3(sin(deg_to_rad(degrees)), -cos(deg_to_rad(degrees)), 0.0) * THIGH
