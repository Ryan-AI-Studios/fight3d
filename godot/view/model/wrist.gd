# The sword arm's wrist stays within what a wrist can do. The sword turns about
# its own line, taking the hand with it, and the elbow swings round the line from
# shoulder to hand. The point and the main hand's place stay where they are.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Arms := preload("res://view/model/arms.gd")
const SwordElbow := preload("res://view/model/sword_elbow.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")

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
## A kick that asks the sword hand most of the way round: how fast it may turn, in
## degrees a tick, and the attack time it is halfway at, where the sword is not then
## eased after it. Eased there, the blade lay flat for one tick between upright ones.
const ROUND_FAST: Dictionary = {"Back Heel": [120.0, 6.0]}
## With no plan the last answer is followed in steps of these many degrees, and
## everything is looked at again only for a wrist bent past HARD.
const STEPS: Array[float] = [16.0, 16.0, 16.0, 4.0]
const HARD: float = 70.0

## The sword's turn about its line from the edge that was asked for, and the
## elbow's swing, in degrees.
var roll: float = 0.0
var swing: float = 0.0
## What aid() moves the hand toward the shoulder by, and leans the blade by (an
## axis as long as the angle in radians). Both are nothing on an attack's live ticks.
var pull := Vector3.ZERO
var lean := Vector3.ZERO
var _fresh: bool = true
## Whether the last pose looked everywhere, which two in a row never do.
var _looked: bool = false
var _looking: bool = false
## The sword hand as last posed, in the chest's space, and the elbow's swing.
var shown: Array = []
var plan := TurnPlan.new()
## As TurnPlan.now(): where the turn is planned to be, or [] to look everywhere.
var planned: Array = []
## As Arms.elbows, for the sword arm.
var elbows: SwordElbow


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
	shown = []
	planned = []
	_looked = false
	_looking = false
	pull = Vector3.ZERO
	lean = Vector3.ZERO


## Takes this pose's turn from the plan where there is one to go by. Call before
## aid() and pose().
func aim(arms: Arms) -> void:
	elbows = arms.elbows
	planned = plan.now() if arms.cutting and elbows != null else []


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
		# Making room is not the pose's own look: that may still look everywhere.
		_looking = false
	var fast: float = INF if _fresh else step
	pull = pull.move_toward(near, PULL_TICK * fast).limit_length(MOST_PULL * give)
	lean = lean.move_toward(tilt, deg_to_rad(LEAN_TICK) * fast).limit_length(deg_to_rad(MOST_LEAN) * give)


# The places from one end to the other, a gap apart.
static func _span(from: float, to: float, gap: float) -> Array:
	var places: Array = []
	var at: float = from
	while at <= to:
		places.append(at)
		at += gap
	return places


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
	var placed: Vector3
	var at_roll: float = roll
	var at_swing: float = swing
	var stood: bool = not _fresh
	if stood:
		placed = arms.place(1, palm, Basis(way, deg_to_rad(roll)) * hand, trunk, deg_to_rad(swing))
	var found: Dictionary = _search(rig, palm, way, hand, trunk, floor_at)
	var best: Vector2 = found.at
	_looked = _looking
	_looking = false
	# A planned turn moves as the plan does, however little time the pose is given.
	var most: float = ROUND_FAST.get(plan.attack, [PER_TICK])[0]
	var near: float = INF if _fresh or not planned.is_empty() else most * step
	_fresh = false
	var turn: float = rad_to_deg(angle_difference(deg_to_rad(roll), deg_to_rad(best.x)))
	roll = wrapf(roll + clampf(turn, -near, near), -180.0, 180.0)
	swing += clampf(best.y - swing, -near, near)
	var held: Basis = Basis(way, deg_to_rad(roll)) * hand
	shown = [(trunk.inverse() * held).get_rotation_quaternion(), swing]
	# Unchanged, the arm is where it was just put.
	if stood and roll == at_roll and swing == at_swing:
		return placed
	return arms.place(1, palm, held, trunk, deg_to_rad(swing))


# The planned turn and swing as this pose's line lets the hand come to them: in
# degrees from the edge that was asked for.
func _near(way: Vector3, hand: Basis, trunk: Basis) -> Vector2:
	var turn: Quaternion = (trunk * Basis(planned[0] as Quaternion) * hand.inverse()) \
			.get_rotation_quaternion()
	var about: float = 2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(way), turn.w)
	return Vector2(wrapf(rad_to_deg(about), -180.0, 180.0), float(planned[1]))


# The turn of the sword and swing of the elbow that bend the wrist least, from
# where the shoulder is now: at (degrees), bent (degrees), stretch (how much of
# the arm is used) and axis (about which the hand would turn to meet the forearm).
func _search(rig: Rig, palm: Vector3, way: Vector3, hand: Basis, trunk: Basis,
		floor_at: float, again: bool = false) -> Dictionary:
	var offset: Vector3 = Rig.QUARTER.inverse() * (rig.rest("WeaponR") - rig.rest("RightHand"))
	var along_hand: Vector3 = Rig.QUARTER.inverse() * knuckles(rig)
	var shoulder: Vector3 = rig.at("RightUpperArm")
	var upper: float = rig.rest("RightUpperArm").distance_to(rig.rest("RightLowerArm"))
	var lower: float = rig.rest("RightLowerArm").distance_to(rig.rest("RightHand"))
	var low: Vector3 = rig.at("Hips")
	var high: Vector3 = rig.at("Neck")
	var usual: Vector3 = trunk * Arms.POLE_RIGHT
	# A planned turn is taken as it is: there is nothing to look for.
	var given: bool = not planned.is_empty() and not plan.finding
	var follow: bool = elbows != null and planned.is_empty() and not _fresh and not again and not plan.finding
	var body: Array = [] if elbows == null or given else elbows.posed(rig)
	var best := Vector2.ZERO
	var out_of: Dictionary = {"bent": 0.0, "stretch": 0.0, "axis": Vector3.ZERO}
	var least: float = INF
	var centre: Vector2 = Vector2.ZERO if planned.is_empty() else _near(way, hand, trunk)
	best = centre
	if follow:
		best = Vector2(roll, swing)
	# A coarse look over everything, then a fine one round the best of it. A
	# planned turn needs no look, and a followed one only steps round the last.
	var gaps: Array = [1.0] if given else (STEPS if follow else [20.0, 4.0])
	var moved: bool = true
	for n: int in gaps.size():
		var gap: float = gaps[n]
		if follow and not moved and gap > STEPS[-1]:
			continue
		var reach_of := Vector2.ONE * (gap if follow else 16.0)
		var from: Vector2 = Vector2(best.x - reach_of.x, maxf(best.y - reach_of.y, -SWING))
		var to: Vector2 = Vector2(best.x + reach_of.x, minf(best.y + reach_of.y, SWING))
		if given:
			from = centre
			to = centre
		elif not follow and n == 0:
			from = Vector2(-180.0, -SWING)
			to = Vector2(160.0, SWING)
		var was: Vector2 = best
		# A followed one looks at the last answer and a step either side of it,
		# within the swing's limits.
		var turns: Array = [wrapf(best.x - gap, -180.0, 180.0), best.x, wrapf(best.x + gap, -180.0, 180.0)] \
				if follow else _span(from.x, to.x, gap)
		var swings: Array = [maxf(best.y - gap, -SWING), best.y, minf(best.y + gap, SWING)] if follow \
				else _span(from.y, to.y, gap)
		for turned: float in turns:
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
			var limits: Array = [] if elbows == null else SwordElbow.span(shoulder, wrist, trunk, 1.0)
			for swung: float in swings:
				var out: Vector3 = side * cos(deg_to_rad(swung)) + across * sin(deg_to_rad(swung))
				if elbows != null:
					out = SwordElbow.toward(limits, swung)
				var elbow: Vector3 = shoulder + (line * cos(angle) + out * sin(angle)) * upper
				var bent: float = rad_to_deg((shoulder + line * span - elbow).angle_to(fingers))
				var cost: float = bent * 0.3 + maxf(bent - EASY, 0.0) * 8.0 + maxf(bent - 62.0, 0.0) * 40.0 \
						+ absf(wrapf(turned, -180.0, 180.0)) * 0.1 + absf(swung) * (0.08 if elbows == null else 0.3)
				if not planned.is_empty():
					cost += (absf(angle_difference(deg_to_rad(centre.x), deg_to_rad(turned))) * 57.3
							+ absf(swung - centre.y)) * 0.5
				elif not _fresh:
					cost += (absf(angle_difference(deg_to_rad(roll), deg_to_rad(turned))) * 57.3
							+ absf(swung - swing)) * 0.25
				cost += maxf(floor_at + LOW - elbow.y, 0.0) * 1000.0
				# The trunk only ever adds, so it is asked of a candidate that could win.
				if cost < least and not given and not follow:
					var inside: float = BODY - elbow.distance_to(
							Geometry3D.get_closest_point_to_segment(elbow, low, high)) if elbows == null \
							else elbows.inside(body, elbow, wrist)
					cost += maxf(inside, 0.0) * 1000.0
				if cost < least:
					least = cost
					best = Vector2(turned, swung)
					var forearm: Vector3 = (shoulder + line * span - elbow).normalized()
					out_of = {"bent": bent, "stretch": reach.length() / (upper + lower),
							"axis": fingers.cross(forearm).normalized()}
		moved = best != was
	if follow:
		# The trunk and head are asked only of the winner, which moves out of them.
		var held: Basis = Basis(way, deg_to_rad(best.x)) * hand
		var wrist: Vector3 = palm - held * offset
		var cleared: float = elbows.cleared(body, shoulder, wrist, trunk, 1.0, best.y, upper, lower)
		if cleared != best.y:
			# The wrist and the floor are asked again of where the elbow now is.
			best.y = cleared
			var reach: Vector3 = wrist - shoulder
			var end: Vector3 = shoulder + reach.normalized() \
					* clampf(reach.length(), absf(upper - lower) + 0.001, upper + lower - 0.0005)
			var elbow: Vector3 = SwordElbow.elbow_at(shoulder, wrist, trunk, 1.0, cleared, upper, lower)
			var forearm: Vector3 = (end - elbow).normalized()
			var fingers: Vector3 = held * along_hand
			out_of.bent = rad_to_deg(forearm.angle_to(fingers))
			out_of.axis = fingers.cross(forearm).normalized()
		var low_elbow: bool = SwordElbow.elbow_at(shoulder, wrist, trunk, 1.0, best.y, upper,
				lower).y < floor_at + LOW
		if (out_of.bent > HARD or low_elbow) and not _looked and not _looking:
			_looking = true
			return _search(rig, palm, way, hand, trunk, floor_at, true)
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
	if ROUND_FAST.has(plan.attack):
		over *= clampf(absf(plan.time() - float(ROUND_FAST[plan.attack][1])) - 0.5, 0.0, 1.0)
	return Basis(axis.normalized(), over)
