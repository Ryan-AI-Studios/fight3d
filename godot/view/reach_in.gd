# A blow is aimed a little past its reach, or deeper than usual, so that it
# touches the skin of the one struck. Looks only: the rules' reach is as it was.
extends RefCounted

const Units := preload("res://view/units.gd")
const ClosePose := preload("res://view/close_pose.gd")

## How far from his middle to the skin a blow meets, by how tall the struck is:
## [height, depth] in meters.
const DEPTH: Array = [[1.55, 0.14], [1.75, 0.17]]
## The same for a slide, which meets the legs: the slighter one's stand nearer
## the front of her.
const LOW_DEPTH: Array = [[1.55, 0.17], [1.75, 0.13]]
## The blow eases back to its usual aim over this far past where it can hit.
const BAND: float = 0.15
## What straightening a kicking leg gives before the body has to go farther.
const LEG: float = 0.06
## The fastest the body steps for any of this, in meters a tick: what the longest
## Heel does today. A blow with little time gets no farther step.
const PER_TICK: float = 0.057
## How high a standing chest is, as a share of height, and the most a foot comes
## down for a shorter head.
const CHEST: float = 0.7
const DROP: float = 0.14
## A tick before it comes down on one, it goes this much of the drop the other
## way: over his head, not through it.
const OVER: float = 0.7
## The farthest an air kick is carried past where its leg alone reaches.
const AIRED: float = 0.3
## The most ticks an air kick's carry is spread over, and how high its foot is
## lifted two ticks before, for one begun from farther off.
const CARRY: float = 5.0
const LIFT: float = 0.22
## How far the heel and sole stand out past the ankle that leads them, by how
## tall the kicker is.
const FOOT: Array = [[1.55, -0.016], [1.75, 0.03]]
## The depth for an air kick, which comes down past the slighter one's shoulder.
const AIR_DEPTH: Array = [[1.55, 0.106], [1.75, 0.17]]
## What is aimed at on one drawn low, in place of his chest: this high in meters,
## by how tall he is. His collarbone, so that a blow comes in level.
const LOW_CHEST: Array = [[1.55, 0.87], [1.75, 0.91]]
## How far short of the other a diving kick's soles keep until it lands, and the
## nearest to him that folded legs hold them.
const SHORT: float = 0.25
const FOLDED: float = 0.15


## The move as a stand-in draws it, with who it is drawn against. seen may say
## how far the other is drawn low ("low", 0 to 1) and which blow this is
## ("blow").
static func told(move: Dictionary, fighter: Dictionary, rules: Dictionary,
		seen: Dictionary = {}) -> Dictionary:
	var out: Dictionary = move.duplicate()
	out.struck = {"height": float(rules.fighters[1 - int(fighter.who)].height) / Units.METER,
			"tall": float(rules.fighters[int(fighter.who)].height) / Units.METER,
			"radius": float(rules.movement.body_radius) / Units.METER,
			"low": seen.get("low", 0.0), "blow": seen.get("blow", [])}
	return out


## Where a kick that is carried to him takes the other to be: as he was when it
## hit, so that one knocked away does not pull the leg after him or let go of it.
static func chest(memory: Dictionary, move: Dictionary, time: float, seen: Vector3) -> Vector3:
	# One drawn low is aimed at where he is drawn, by a blow that can hit him
	# there: a high one goes over him, and a low one is at his legs already.
	if move.has("struck") and seen != Vector3.INF and move.height == "mid":
		_recall(memory, move, time, float(move.start) - 1.0)
		var height: float = move.struck.height
		seen.y -= (height * CHEST - depth(height, LOW_CHEST)) * float(move.struck.low)
	if (leaps(move) or dives(move) or slides(move) or cuts(move) or airs(move)) and seen != Vector3.INF:
		# How far off he was going to be as it lands, as it looked when the blow
		# began. One who walks away after that does not drag it after him.
		var start: float = float(move.start) - 1.0
		_recall(memory, move, time, start)
		var now: float = seen.x - _left(move, time, start)
		# One who walks in before it can hit is taken where he has come to: hit
		# and knocked away from there, he does not draw it out after him.
		if time <= float(move.start) or not memory.has("lands_at"):
			memory.lands_at = minf(now, float(memory.get("lands_at", INF)))
		move.lands_at = minf(now, memory.lands_at)
	return ClosePose.kept(memory, move, time, seen) if aims(move) or leaps(move) or dives(move) or slides(move) or airs(move) else seen


# What is remembered of one blow. Look only: who wins comes from sim/, which
# never sees it, so a view that has jumped in time may draw a blow a few cm off
# for a moment. Another blow, or a jump, settles it anew from what is seen.
# Today a rewind replays inside the session and the view is handed each tick
# once. Online, a correction may move the two under a blow already carried:
# work for the online milestone.
static func _recall(memory: Dictionary, move: Dictionary, time: float, start: float) -> void:
	var blow: Array = move.struck.blow
	if blow.is_empty():
		blow = [move.name]
	if memory.get("blow") != blow or time < float(memory.time):
		memory.blow = blow
		for key: String in ["lands_at", "close_chest", "low"]:
			# A close strike's chest is its own, just put there by kept().
			if key != "close_chest" or not move.has("close"):
				memory.erase(key)
	memory.time = time
	# How far he was drawn low as it came in: the blow stays aimed there.
	if time <= start or not memory.has("low"):
		memory.low = move.struck.low
	move.struck.low = memory.low


static func aims(move: Dictionary) -> bool:
	return move.has("struck") and move.kind == "kick" and move.height == "high"


static func leaps(move: Dictionary) -> bool:
	return move.has("struck") and move.kind == "kick" and move.height == "mid" \
			and move.direction == "up"


static func airs(move: Dictionary) -> bool:
	return move.has("struck") and move.kind == "kick" and move.height == "mid" \
			and move.direction == "air"


## How much farther an air kick is carried, given how far ahead its ankle comes
## by the usual step, in meters. seen is the chest.
static func carried(move: Dictionary, seen: Vector3, ankle: float) -> float:
	if not airs(move) or seen == Vector3.INF:
		return 0.0
	var there := Vector3(minf(seen.x, float(move.get("lands_at", INF))), seen.y, seen.z)
	return clampf(there.x - depth(move.struck.height, AIR_DEPTH) - depth(move.struck.tall, FOOT) - ankle, 0.0, AIRED) \
			* on(move, there)


static func slides(move: Dictionary) -> bool:
	return move.has("struck") and move.kind == "kick" and move.height == "low" \
			and move.direction == "run"


static func dives(move: Dictionary) -> bool:
	return move.has("struck") and move.kind == "kick" and move.direction == "perch"


## How much farther than usual a diving kick is carried, for one it can still
## hit. None at one too far off.
static func dived(move: Dictionary, seen: Vector3, usual: float) -> float:
	if not dives(move) or seen == Vector3.INF:
		return 0.0
	var from: float = maxf(usual, float(move.reach) / Units.METER)
	return maxf(seen.x - depth(move.struck.height) - from, 0.0) * on(move, seen)


## Where its soles are at time: at out as it lands, and folded back before that as
## far as they must be to stay short of him. start is as the dive has it.
static func soles(move: Dictionary, seen: Vector3, out: float, time: float,
		start: float) -> float:
	if not dives(move) or seen == Vector3.INF:
		return out
	var early: float = minf(out, maxf(seen.x - depth(move.struck.height) - SHORT, FOLDED))
	return lerpf(early, out, clampf(time - start + 1.0, 0.0, 1.0))


## The cuts that are sent past their reach, to the skin.
const CUTS: Array[String] = ["First Wind"]


static func cuts(move: Dictionary) -> bool:
	return move.has("struck") and move.name in CUTS


## How much farther than its reach a cut or a slide is aimed, for one it can
## still hit.
static func cut(move: Dictionary, seen: Vector3) -> float:
	if not (cuts(move) or slides(move)) or seen == Vector3.INF:
		return 0.0
	# By where he will be as it lands: a slide is still on its way.
	var there := Vector3(float(move.get("lands_at", seen.x)), seen.y, seen.z)
	var skin: float = Vector2(there.x, there.z).length() \
			- depth(move.struck.height, LOW_DEPTH if slides(move) else DEPTH)
	return maxf(skin - float(move.reach) / Units.METER, 0.0) * on(move, there)


## Where a blow is aimed that usually goes to at: for a close knee, whose hips
## go farther for one it can still hit, to his skin, up to a most. Depth and most by his build; less, by the kicker's.
const KNEE_DEPTH: Array = [[1.55, 0.165], [1.75, 0.222]]
const KNEE_MOST: Array = [[1.55, 0.09], [1.75, 0.045]]
const KNEE_LESS: Array = [[1.55, 0.0], [1.75, 0.06]]
const KNEE_OWN_MOST: Array = [[1.55, 0.09], [1.75, 0.032]]


static func kneed(move: Dictionary, seen: Vector3, at: float) -> float:
	if move.get("close", "") != "knee" or not move.has("struck") or seen == Vector3.INF:
		return at
	var skin: float = Vector2(seen.x, seen.z).length() - depth(move.struck.height, KNEE_DEPTH)
	return at + clampf(skin - at - depth(move.struck.tall, KNEE_LESS), 0.0,
			minf(depth(move.struck.height, KNEE_MOST), depth(move.struck.tall, KNEE_OWN_MOST))) * on(move, seen)


static func depth(height: float, table: Array = DEPTH) -> float:
	var low: Array = table[0]
	var high: Array = table[table.size() - 1]
	return lerpf(low[1], high[1], clampf((height - float(low[0])) / (float(high[0]) - float(low[0])), 0.0, 1.0))


## How many meters farther than usual the blow is aimed, to reach the one at
## seen. None for one too far off to be hit, and no jump on the way there.
static func past(move: Dictionary, seen: Vector3, usual: float) -> float:
	if not aims(move) or seen == Vector3.INF:
		return 0.0
	return maxf(seen.x - depth(move.struck.height) - usual, 0.0) * on(move, seen)


## The step: the usual one, and as much of more as the ticks it has can carry.
static func step(usual: float, more: float, ticks: float) -> float:
	return usual + clampf(more, 0.0, maxf(PER_TICK * ticks - usual, 0.0))


## How far down the kicking foot comes for one whose head is lower.
static func drop(move: Dictionary, seen: Vector3) -> float:
	if not aims(move) or seen == Vector3.INF:
		return 0.0
	# His chest is this much under the striker's own.
	return clampf(seen.y - float(move.struck.tall) * CHEST, -DROP, 0.0) * on(move, seen)


static func on(move: Dictionary, seen: Vector3) -> float:
	var hit: float = float(move.reach) / Units.METER + float(move.struck.radius)
	return clampf((hit + BAND - Vector2(seen.x, seen.z).length()) / BAND, 0.0, 1.0)


## Where his chest will be as a blow that travels lands, or INF for none.
static func then(move: Dictionary, seen: Vector3, time: float, start: float) -> Vector3:
	if not move.has("struck") or seen == Vector3.INF:
		return Vector3.INF
	return Vector3(minf(seen.x - _left(move, time, start), float(move.get("lands_at", INF))),
			seen.y, seen.z)


# How far a blow that travels has still to go.
static func _left(move: Dictionary, time: float, start: float) -> float:
	return float(move.travel) / Units.METER * clampf(1.0 - time / maxf(start, 1.0), 0.0, 1.0)


static func can(move: Dictionary, there: Vector3) -> float:
	return 0.0 if there == Vector3.INF else on(move, there)

