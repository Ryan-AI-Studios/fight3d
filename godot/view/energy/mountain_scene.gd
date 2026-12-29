# Where the two bodies, the staff, the peak and the camera are in Five Finger
# Mountain's held scene, worked out from how far it has got and nothing else.
# Ticks count from its first.
extends RefCounted

const Scene := preload("res://view/energy/ultimate_scene.gd")
const BodyPose := preload("res://view/body_pose.gd")
const Poses := preload("res://view/energy/mountain_poses.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")
const StandParts := preload("res://view/stand_parts.gd")
const Units := preload("res://view/units.gd")

## He hops onto the planted staff, it grows, he sits, it all drops, lands,
## throws its ring of ink, shrinks back under him, he is down, stands at ease
## and yawns.
const HOP: int = 45
const GROW: int = 62
const SIT: int = 150
const DROP: int = 238
const LAND: int = 240
const RING: int = 246
const SHRINK: int = 248
const DOWN: int = 284
const EASED: int = 298
const YAWN: int = 304
## The camera's cut to the whole mountain.
const WIDE: int = 112
## The planted staff's top, how high the peak's foot hangs and how high above
## its foot he sits.
const TOP: float = MonkeyPose.HALF * 2.0 + StandParts.CLEAR + 0.005
const HANGS: float = 2.4
const SEAT: float = 2.6
const PLANTED: float = 0.45
## How far to the side of the other's chest he lands, on the far side from the
## camera, and how far a fallen body reaches from where it stood.
const BESIDE: float = 0.95
const CHEST: float = 0.35
const FALLEN: float = 1.4


static func _spot(from: Vector3, way: Vector3, forward: float, right: float) -> Vector3:
	return from + way * forward + Vector3(-way.z, 0.0, way.x) * right


## {"from", "to", "way", "across", "head", "plant", "rest", "turned", "staff"}:
## the two places, which way is the camera's side and which way the other's head
## falls, where the staff is planted, where he ends up, which way he then faces
## and where the staff then stands.
static func places(state: Dictionary, rules: Dictionary) -> Dictionary:
	var who: int = Scene.striker(state)
	var mine: Dictionary = state.fighters[who]
	var theirs: Dictionary = state.fighters[1 - who]
	var from: Vector3 = Units.point(mine.x, 0, mine.z)
	var to: Vector3 = Units.point(theirs.x, 0, theirs.z)
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
	way = way.normalized() if way.length() > 0.001 else Vector3.RIGHT
	var across := Vector3(-way.z, 0.0, way.x)
	var angle: float = Units.radians(int(state.get("view", 0)))
	if across.dot(Vector3(-sin(angle), 0.0, cos(angle))) < 0.0:
		across = -across
	var limit: float = float(rules.arena.radius) / Units.METER - Scene.INSIDE
	# Away from him as one falls, unless that lays the other through the wall.
	var head: Vector3 = way if (to + way * FALLEN).length() <= limit + Scene.INSIDE else -way
	# Beyond the fallen one from the camera, so that neither hides the other.
	var chest: Vector3 = to + head * CHEST
	var rest: Vector3 = (chest - across * BESIDE).limit_length(limit)
	# A wall that brings him back onto the other sends him toward the middle.
	if rest.distance_to(chest) < BESIDE * 0.6:
		rest = chest - chest.normalized() * BESIDE
	var toward: Vector3 = (chest - rest).normalized()
	var scale: float = float(rules.fighters[mine.who].height) / Units.METER / MonkeyPose.TALL
	return {"from": from, "to": to, "way": way, "across": across, "head": head,
			"plant": _spot(from, way, PLANTED, 0.02), "rest": rest,
			"turned": atan2(-toward.z, toward.x),
			"staff": _spot(rest, toward, 0.12 * scale, 0.38 * scale)}


## {"foot", "swell", "seat", "column"}: the peak's foot and its size from 0 to
## 1, the point he rides, and the grown staff as [base, top, radius] or [].
static func path(t: float, spots: Dictionary) -> Dictionary:
	var plant: Vector3 = spots.plant
	var to: Vector3 = spots.to
	var swell: float = smoothstep(105.0, 215.0, t)
	var over: float = smoothstep(108.0, 215.0, t)
	var flat: Vector3 = plant.lerp(to, over)
	var top: float = lerpf(TOP, HANGS + SEAT, smoothstep(float(GROW), 158.0, t))
	if t >= float(DROP):
		var fall: float = clampf((t - DROP) / float(LAND - DROP), 0.0, 1.0)
		flat = to
		top = lerpf(HANGS + SEAT, SEAT, fall * fall * fall)
		swell = 1.0
	var foot := Vector3(flat.x, top - SEAT * swell, flat.z)
	var column: Array = []
	if t >= float(SHRINK):
		var shrunk: float = smoothstep(float(SHRINK), float(DOWN), t)
		flat = to.lerp(spots.staff, shrunk)
		swell = 1.0 - shrunk
		top = maxf(SEAT * swell, TOP)
		foot = Vector3(flat.x, 0.0, flat.z)
		if t < float(EASED):
			# The staff shows only once the rock is lower than its top.
			var sunk: float = smoothstep(TOP / SEAT - 0.12, TOP / SEAT + 0.08, swell)
			column = [foot, Vector3(flat.x, lerpf(top, 0.3, sunk), flat.z), lerpf(0.3, 0.0225, shrunk)]
	elif t >= float(HOP) + 4.0:
		# It lets go of the peak before that falls.
		var held: float = 1.0 - smoothstep(float(DROP) - 24.0, float(DROP) - 8.0, t)
		if held > 0.0:
			# Once the peak is under him the staff ends inside the rock.
			var sunk: float = smoothstep(0.12, 0.4, swell)
			column = [plant, Vector3(flat.x, lerpf(top, foot.y + 0.3, sunk), flat.z),
					lerpf(0.0225, 0.34, swell) * held]
	return {"foot": foot, "swell": swell, "seat": Vector3(flat.x, top, flat.z), "column": column}


static func bodies(t: float, state: Dictionary, rules: Dictionary, heights: Array[float],
		_mouth: Vector3, _along: Vector3) -> Dictionary:
	var who: int = Scene.striker(state)
	var spots: Dictionary = places(state, rules)
	var way: Vector3 = spots.way
	var yaw: float = atan2(-way.z, way.x)
	var at: Array[Vector3] = [spots.to, spots.to]
	var turned: Array[float] = [yaw + PI, yaw + PI]
	var pose: Array[Dictionary] = [{}, {}]
	var face: Array[String] = ["pain", "pain"]
	face[1 - who] = "shock" if t < float(HOP) else "pain"
	var ride: Dictionary = path(t, spots)
	var place: Vector3 = spots.from
	if t >= float(EASED):
		place = spots.rest
	elif t >= float(DOWN):
		var part: float = (t - DOWN) / float(EASED - DOWN)
		var high: Vector3 = ride.seat
		place = high.lerp(spots.rest, part) + Vector3.UP * 0.35 * sin(PI * part)
	elif t >= float(GROW):
		var sitting: float = smoothstep(float(SIT), float(SIT) + 12.0, t) \
				- smoothstep(float(DOWN) - 14.0, float(DOWN), t)
		place = (ride.seat as Vector3) + Vector3.DOWN * 0.04 * sitting
	elif t >= float(HOP):
		var part: float = (t - HOP) / float(GROW - HOP)
		var on: Vector3 = (spots.plant as Vector3) + Vector3.UP * TOP
		place = (spots.from as Vector3).lerp(on, part) + Vector3.UP * 0.5 * sin(PI * part)
	at[who] = place
	turned[who] = lerp_angle(yaw, spots.turned, smoothstep(float(DOWN), float(EASED), t))
	pose[who] = Poses.striker(t, heights[who])
	# Up there he turns most of the way to the camera, to be read at that size.
	var across: Vector3 = spots.across
	var shown: float = smoothstep(float(GROW) - 8.0, float(GROW) + 10.0, t) \
			- smoothstep(float(DOWN) - 14.0, float(DOWN), t)
	turned[who] = lerp_angle(turned[who], atan2(-across.z, across.x), 0.8 * shown)
	# He falls under the peak, where turning him is not seen.
	if t >= float(LAND) and (spots.head as Vector3).dot(way) < 0.0:
		turned[1 - who] = yaw
	# At his ease up there, until it all comes down.
	face[who] = "shout" if t >= float(DROP) - 6.0 and t < float(RING) \
			else ("serene" if t >= float(GROW) and t < float(DROP) else "neutral")
	pose[1 - who] = _struck(t, rules, heights[1 - who])
	return {"at": at, "yaw": turned, "pose": pose, "face": face, "sheathed": -1000.0}


# Looking up as it comes; from the moment it lands, flat on the floor.
static func _struck(t: float, rules: Dictionary, height: float) -> Dictionary:
	if t >= float(LAND):
		return {"action": "lie", "action_tick": 20}
	var pose: Dictionary = BodyPose.of("stagger", 8.0, rules, height)
	pose.lean = lerpf(pose.lean, -0.45, smoothstep(float(SIT), float(SIT) + 40.0, t))
	return pose


## {"from", "to", "fov"}: still pictures joined by cuts, as a large thing moving
## past the eye would flash. Close as he plants the staff; both as he hops on
## and rides it up; wide as the mountain hangs and falls;
## the two once it is gone. The side it is on comes from the state's view angle.
static func camera(t: float, state: Dictionary, rules: Dictionary, height: float,
		_side: Vector3) -> Dictionary:
	var spots: Dictionary = places(state, rules)
	var from: Vector3 = spots.from
	var to: Vector3 = spots.to
	var across: Vector3 = spots.across
	if t < float(HOP):
		var head: Vector3 = from + Vector3.UP * height * 0.72 + (spots.way as Vector3) * 0.3
		return {"from": head + across * 3.0 + Vector3.UP * 0.15, "to": head, "fov": 36.0}
	if t < float(WIDE):
		var both: Vector3 = ((spots.plant as Vector3) + to) * 0.5 + Vector3.UP * 2.9
		return {"from": both + across * 9.8, "to": both, "fov": 40.0}
	var middle: Vector3 = (from + to) * 0.5
	if t < float(DOWN):
		# Far enough to hold the floor and all of him under the health bars.
		var far: float = 10.6 + from.distance_to(to)
		return {"from": middle + across * far + Vector3.UP * 1.7,
				"to": middle + Vector3.UP * 3.2, "fov": 44.0}
	var between: Vector3 = (to + (spots.head as Vector3) * CHEST + (spots.rest as Vector3)) * 0.5 \
			+ Vector3.UP * 1.3
	return {"from": between + across * 5.6 + Vector3.UP * 1.5, "to": between, "fov": 36.0}
