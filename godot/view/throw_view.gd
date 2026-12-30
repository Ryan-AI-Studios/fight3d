# Where a throw is drawn. The rules hold the two up to a meter and more apart and
# move them at once; on screen the held one is drawn up to the grip, goes over
# the thrower's hip and lands on its back, and the thrower turns along. Nothing
# here changes a state.
extends RefCounted

const Units := preload("res://view/units.gd")
const Throws := preload("res://sim/throws.gd")
const Reactions := preload("res://sim/reactions.gd")
const Actions := preload("res://sim/actions.gd")
const Keys := preload("res://view/model/throw_keys.gd")

## Meters between the two while one holds the other.
const GRIP: float = 0.62
## Ticks to draw up to the grip, and to let go of it.
const CLOSE: float = 4.0
const LET_GO: float = 6.0
## How high and how far to the thrower's side the body's middle goes.
const OVER: float = 0.45
const ASIDE: float = 0.45

## Ticks into the other's lying over which a free thrower comes up into guard.
const GUARD: float = 7.0
## Ticks of the flight: those of a fall, so that the back meets the floor on the
## tick its effect plays.
var flight: float = 20.0
## Per holder, how far the held one was drawn from his place, for a break.
var _gap: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Per holder, where it stood while holding: at the arena's edge the rules move
## both in as the toss begins.
var _stood: Array[Vector3] = [Vector3.INF, Vector3.INF]


## Call with every state, in order.
func observe(state: Dictionary) -> void:
	for i: int in 2:
		var holder: Dictionary = state.fighters[i]
		# Only this hold and its toss may use where it stood.
		if not holder.action in [Throws.HOLD, Throws.TOSS]:
			_stood[i] = Vector3.INF
		if holder.action != Throws.HOLD:
			# A later break, without a hold seen, must not use this one.
			if holder.action != Throws.BROKE:
				_gap[i] = Vector3.ZERO
			continue
		_stood[i] = _point(holder)
		var held: Dictionary = state.fighters[1 - i]
		var other: Vector3 = _point(held)
		_gap[i] = drawn_up(_point(holder), other, float(held.action_tick) / CLOSE) - other


## The held one's place, closed up to the grip as far as part says.
static func drawn_up(holder: Vector3, held: Vector3, part: float) -> Vector3:
	var away := Vector3(held.x - holder.x, 0.0, held.z - holder.z)
	var near: Vector3 = holder + away.limit_length(GRIP)
	return held.lerp(Vector3(near.x, held.y, near.z), clampf(part, 0.0, 1.0))


## Changes what is drawn of one fighter for this frame. drawn holds "at", "yaw"
## and, for a body in flight, "middle" (where it is in the world) and "turn";
## for a throw drawn from tables, "throw" as well (see throw_body.gd), its frame
## still in the world. time is the fighter's action tick with its fraction,
## other_time the other's. All of it comes from the states, so that time gone
## back draws the same.
func place(drawn: Dictionary, fighter: Dictionary, other: Dictionary, index: int,
		time: float, other_time: float, fighters: Array) -> void:
	var at: Vector3 = drawn.at
	var mine: String = fighters[fighter.who].name
	var theirs: String = fighters[other.who].name
	if fighter.action == Throws.HELD:
		drawn.at = drawn_up(_point(other), at, time / CLOSE)
		_tell(drawn, other, theirs, mine, "thrown", other, time, 1 - index)
	elif fighter.action == Throws.HOLD:
		_tell(drawn, fighter, mine, theirs, "throws", fighter, time, index)
	elif fighter.action == Throws.BROKE:
		drawn.at = at + _gap[1 - index] * clampf(1.0 - time / LET_GO, 0.0, 1.0)
	elif fighter.action == Reactions.FALL and fighter.down_by == Reactions.THROW \
			and other.action == Throws.TOSS:
		var keyed: bool = _tell(drawn, other, theirs, mine, "thrown", other, Keys.TOSS + time, 1 - index)
		_fly(drawn, other, other_time, float(fighters[fighter.who].height) / Units.METER)
		if keyed:
			drawn.middle = (drawn.throw.frame as Transform3D) \
					* (Keys.at(Keys.SETS[drawn.throw.kind].THROWN, "hips",
							minf(drawn.throw.t, Keys.END)) as Vector3) \
					+ Vector3.UP * 0.1
	elif fighter.action == Reactions.LIE and fighter.down_by == Reactions.THROW \
			and _kind(other, theirs, mine) != "":
		drawn.throw = {"role": "thrown", "t": Keys.END + time, "kind": _kind(other, theirs, mine)}
	elif fighter.action == Actions.IDLE and other.action == Reactions.LIE \
			and other.down_by == Reactions.THROW and other_time < GUARD:
		# Free, he comes up into guard; anything he does takes over at once.
		_tell(drawn, fighter, mine, theirs, "throws", fighter, Keys.END + other_time, index)
	elif fighter.action == Throws.TOSS:
		var yaw: float = -Units.radians(fighter.facing)
		var keyed: bool = _tell(drawn, fighter, mine, theirs, "throws", fighter, Keys.TOSS + time, index)
		var part: float = smoothstep(0.0, 1.0, time / (6.0 if keyed else flight))
		# Right round for a throw to the far side, and a twist of the hips for one
		# that keeps the sides.
		if int(fighter.throw_away) != 0:
			drawn.yaw = yaw + PI - PI * part
		else:
			drawn.yaw = float(drawn.yaw) - sin(PI * part) * 0.7


## Turns a throw's frame from the world to the drawn fighter's own space.
static func seen_by(drawn: Dictionary, body: Transform3D) -> void:
	if drawn.has("throw") and drawn.throw.has("frame"):
		drawn.throw.frame = body.affine_inverse() * (drawn.throw.frame as Transform3D)


# The name of this throw's tables, or "" for one that has none yet. They are made
# for two bodies of unlike size and weapon.
static func _kind(holder: Dictionary, holders: String, others: String) -> String:
	var name: String = holders.to_lower() + ("_back" if int(holder.throw_away) != 0 else "_forward")
	return name if holders != others and Keys.SETS.has(name) else ""


# Puts what throw_body.gd needs into drawn, if this throw has tables, and says so.
func _tell(drawn: Dictionary, holder: Dictionary, holders: String, others: String,
		role: String, state: Dictionary, count: float, by: int) -> bool:
	var kind: String = _kind(holder, holders, others)
	if kind == "":
		return false
	var from: Vector3 = _point(holder)
	# Both are carried in with it, not jumped.
	if count >= Keys.TOSS and _stood[by] != Vector3.INF:
		from = _stood[by].lerp(from, smoothstep(Keys.TOSS, Keys.TOSS + 10.0, count))
	drawn.throw = {"role": role, "t": count, "kind": kind,
			"frame": Transform3D(Basis(Vector3.UP, _way(state)), from)}
	return true


# The yaw from the holder to where the held one stood: a throw to the far side
# has turned him round since.
static func _way(holder: Dictionary) -> float:
	var turned: bool = holder.action != Throws.HOLD and int(holder.throw_away) != 0
	return -Units.radians(holder.facing) + (PI if turned else 0.0)


# The body's middle goes from where it was held, up and past the thrower's side,
# to where it lies, turning head over heels to come down on its back.
func _fly(drawn: Dictionary, holder: Dictionary, time: float, height: float) -> void:
	var part: float = clampf(time / flight, 0.0, 1.0)
	var eased: float = smoothstep(0.0, 1.0, part)
	var lying: Vector3 = (drawn.at as Vector3) \
			+ Basis(Vector3.UP, float(drawn.yaw)) * Vector3(-height * 0.1, 0.15, 0.0)
	var from := Basis(Vector3.UP, _way(holder))
	var start: Vector3 = _point(holder) + from * Vector3(GRIP, height * 0.5, 0.0)
	var arc: float = sin(PI * eased)
	drawn.middle = start.lerp(lying, eased) + Vector3.UP * OVER * arc + from * Vector3.BACK * ASIDE * arc
	drawn.turn = -PI * 1.5 * eased


static func _point(fighter: Dictionary) -> Vector3:
	return Units.point(fighter.x, fighter.y, fighter.z)
