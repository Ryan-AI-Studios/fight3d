# The sword arm's wrist stays within what a wrist can do. The sword turns about
# its own line, taking the hand with it, and the elbow swings round the line from
# shoulder to hand. The point and the main hand's place stay where they are.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Arms := preload("res://view/model/arms.gd")

## The furthest the elbow swings either way, in degrees.
const SWING: float = 140.0
## The most the hand's turn or the elbow's swing changes in a tick.
const PER_TICK: float = 60.0
## A wrist bent further than this is worth turning for.
const EASY: float = 50.0
## The elbow keeps this far from the middle of the trunk.
const BODY: float = 0.15
## The furthest aid() leans the blade, in degrees, and pulls the hand, in meters,
## and how much of each may change in a tick.
const MOST_LEAN: float = 20.0
const MOST_PULL: float = 0.1
const LEAN_TICK: float = 4.0
const PULL_TICK: float = 0.025
## A wrist that stays bent further than this is given room.
const ROOMY: float = 62.0
## An arm longer than this share of its length has no elbow left to swing.
const STRETCHED: float = 0.93
## The elbow stays this far above the floor.
const LOW: float = 0.07

## The sword's turn about its line from the edge that was asked for, and the
## elbow's swing, in degrees.
var roll: float = 0.0
var swing: float = 0.0
## What aid() moves the hand toward the shoulder by, and leans the blade by (an
## axis as long as the angle in radians). Both are nothing on an attack's live ticks.
var pull := Vector3.ZERO
var lean := Vector3.ZERO
var _fresh: bool = true


## Which way the right hand runs from its wrist, at rest.
static func knuckles(rig: Rig) -> Vector3:
	if rig.id("RightMiddleProximal") >= 0:
		return (rig.rest("RightMiddleProximal") - rig.rest("RightHand")).normalized()
	return (rig.rest("RightHand") - rig.rest("RightLowerArm")).normalized()


## The angle between the sword arm's forearm and its hand, in degrees.
static func bend(rig: Rig) -> float:
	var forearm: Vector3 = rig.at("RightHand") - rig.at("RightLowerArm")
	return rad_to_deg(forearm.angle_to(rig.turned("RightHand") * knuckles(rig)))


func reset() -> void:
	_fresh = true
	pull = Vector3.ZERO
	lean = Vector3.ZERO


## Gives a wrist that hand and elbow cannot ease some room: first the hand comes
## closer, then the blade leans. give runs from 0, on live ticks, to 1; wanted is
## whether this pose may ask for either at all. Call before the hands are placed
## for good, with the sword arm roughly posed.
func aid(rig: Rig, palm: Vector3, way: Vector3, hand: Basis, trunk: Basis, step: float,
		give: float, wanted: bool, floor_at: float) -> void:
	var near := Vector3.ZERO
	var tilt := Vector3.ZERO
	if wanted and give > 0.0:
		var found: Dictionary = _search(rig, palm, way, hand, trunk, floor_at)
		if found.stretch > STRETCHED and found.bent > ROOMY:
			near = (rig.at("RightUpperArm") - palm).normalized() \
					* MOST_PULL * clampf((found.bent - ROOMY) / 12.0, 0.0, 1.0)
			found = _search(rig, palm + near, way, hand, trunk, floor_at)
		if found.bent > ROOMY:
			tilt = found.axis * deg_to_rad(minf(found.bent - ROOMY, MOST_LEAN))
	var fast: float = INF if _fresh else step
	pull = pull.move_toward(near, PULL_TICK * fast).limit_length(MOST_PULL * give)
	lean = lean.move_toward(tilt, deg_to_rad(LEAN_TICK) * fast).limit_length(deg_to_rad(MOST_LEAN) * give)


## The turn lean stands for.
func leaning() -> Basis:
	return Basis(lean.normalized(), lean.length()) if lean.length() > 0.0001 else Basis.IDENTITY


## Poses the sword arm, already placed once, with the easiest wrist. hand is the
## socket's orientation with the edge as asked for, way the sword's line and step
## the ticks since the last pose. Returns where the palm got to.
func pose(arms: Arms, palm: Vector3, way: Vector3, hand: Basis, trunk: Basis, step: float,
		floor_at: float) -> Vector3:
	var rig: Rig = arms.rig
	# Where the last answer leaves the shoulder, which comes forward to reach.
	if not _fresh:
		arms.place(1, palm, Basis(way, deg_to_rad(roll)) * hand, trunk, deg_to_rad(swing))
	var best: Vector2 = _search(rig, palm, way, hand, trunk, floor_at).at
	var near: float = INF if _fresh else PER_TICK * step
	_fresh = false
	var turn: float = rad_to_deg(angle_difference(deg_to_rad(roll), deg_to_rad(best.x)))
	roll = wrapf(roll + clampf(turn, -near, near), -180.0, 180.0)
	swing += clampf(best.y - swing, -near, near)
	return arms.place(1, palm, Basis(way, deg_to_rad(roll)) * hand, trunk, deg_to_rad(swing))


# The turn of the sword and swing of the elbow that bend the wrist least, from
# where the shoulder is now: at (degrees), bent (degrees), stretch (how much of
# the arm is used) and axis (about which the hand would turn to meet the forearm).
func _search(rig: Rig, palm: Vector3, way: Vector3, hand: Basis, trunk: Basis,
		floor_at: float) -> Dictionary:
	var offset: Vector3 = Rig.QUARTER.inverse() * (rig.rest("WeaponR") - rig.rest("RightHand"))
	var along_hand: Vector3 = Rig.QUARTER.inverse() * knuckles(rig)
	var shoulder: Vector3 = rig.at("RightUpperArm")
	var upper: float = rig.rest("RightUpperArm").distance_to(rig.rest("RightLowerArm"))
	var lower: float = rig.rest("RightLowerArm").distance_to(rig.rest("RightHand"))
	var low: Vector3 = rig.at("Hips")
	var high: Vector3 = rig.at("Neck")
	var usual: Vector3 = trunk * Arms.POLE_RIGHT
	var best := Vector2.ZERO
	var out_of: Dictionary = {"bent": 0.0, "stretch": 0.0, "axis": Vector3.ZERO}
	var least: float = INF
	# A coarse look over everything, then a fine one round the best of it.
	for fine: bool in [false, true]:
		var gap: float = 4.0 if fine else 20.0
		var from := Vector2(best.x - 16.0, maxf(best.y - 16.0, -SWING)) if fine else Vector2(-180.0, -SWING)
		var to := Vector2(best.x + 16.0, minf(best.y + 16.0, SWING)) if fine else Vector2(160.0, SWING)
		var turned: float = from.x
		while turned <= to.x:
			var held: Basis = Basis(way, deg_to_rad(turned)) * hand
			var wrist: Vector3 = palm - held * offset
			var fingers: Vector3 = held * along_hand
			var reach: Vector3 = wrist - shoulder
			var span: float = clampf(reach.length(), absf(upper - lower) + 0.001, upper + lower - 0.0005)
			var line: Vector3 = reach.normalized()
			var side: Vector3 = (usual - line * usual.dot(line)).normalized()
			var across: Vector3 = line.cross(side)
			var angle: float = acos(clampf(
					(upper * upper + span * span - lower * lower) / (2.0 * upper * span), -1.0, 1.0))
			var swung: float = from.y
			while swung <= to.y:
				var out: Vector3 = side * cos(deg_to_rad(swung)) + across * sin(deg_to_rad(swung))
				var elbow: Vector3 = shoulder + (line * cos(angle) + out * sin(angle)) * upper
				var bent: float = rad_to_deg((shoulder + line * span - elbow).angle_to(fingers))
				var cost: float = bent * 0.3 + maxf(bent - EASY, 0.0) * 8.0 + maxf(bent - 62.0, 0.0) * 40.0 \
						+ absf(wrapf(turned, -180.0, 180.0)) * 0.1 + absf(swung) * 0.08
				if not _fresh:
					cost += (absf(angle_difference(deg_to_rad(roll), deg_to_rad(turned))) * 57.3
							+ absf(swung - swing)) * 0.25
				var inside: float = BODY - elbow.distance_to(
						Geometry3D.get_closest_point_to_segment(elbow, low, high))
				cost += (maxf(inside, 0.0) + maxf(floor_at + LOW - elbow.y, 0.0)) * 1000.0
				if cost < least:
					least = cost
					best = Vector2(turned, swung)
					var forearm: Vector3 = (shoulder + line * span - elbow).normalized()
					out_of = {"bent": bent, "stretch": reach.length() / (upper + lower),
							"axis": fingers.cross(forearm).normalized()}
				swung += gap
			turned += gap
	out_of.at = best
	return out_of


## The turn a sword may take, hand and all, where nothing asks it to point anywhere
## (a kick): toward the forearm, until the wrist that holds it is easy.
func ease_sword(rig: Rig) -> Basis:
	var forearm: Vector3 = (rig.at("RightHand") - rig.at("RightLowerArm")).normalized()
	var fingers: Vector3 = (rig.turned("RightHand") * knuckles(rig)).normalized()
	var axis: Vector3 = fingers.cross(forearm)
	var over: float = fingers.angle_to(forearm) - deg_to_rad(EASY)
	if over <= 0.0 or axis.length() < 0.001:
		return Basis.IDENTITY
	return Basis(axis.normalized(), over)
