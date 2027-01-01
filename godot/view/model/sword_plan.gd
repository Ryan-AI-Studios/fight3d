# Where the second arm goes to stay out of the chest and head through a strike,
# worked out a tick at a time by tests/make_sword_arms.gd and evened over a few.
# Posing looks for it afresh each time otherwise, and takes one answer or another
# whole: two all but equal poses then draw the elbow a hand's width apart. This
# depends on the move and the attack's time alone, so a rewind draws the same.
extends RefCounted

const Rows := preload("res://view/model/sword_arms.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")

## A tick's numbers: the hilt's way out in the chest's space, in meters, the
## chest's turn right in radians, and each elbow's swing out, left then right, in
## degrees.
const WIDE: int = 6

## For tests/make_sword_arms.gd: looks afresh, whatever is planned.
static var finding: bool = false


## The numbers at this attack time and then how much of them to take: an entry
## names the ticks after which it begins, hands back from and has ended, and the
## share is 1 down to 0 over the handing back. [] outside those, for a strike that is not planned, or a
## model whose arms are not the length, upper and lower, the plan was made for.
static func at(name: String, time: float, move: Dictionary, arms: Vector2) -> Array:
	if finding or move.is_empty() or not Rows.ARMS.has(name) \
			or arms.distance_to(Vector2(Rows.LENGTHS[0], Rows.LENGTHS[1])) > 0.005:
		return []
	var entry: Array = Rows.ARMS[name]
	var rows: Array = entry[1]
	var count: int = rows.size() / WIDE
	# The first row is for attack time 0.
	var timed: float = TurnPlan.retimed(time, move, entry[0])
	var back: Array = entry[3]
	# Asked of the time itself: held to the rows, one before them would pass for the first.
	if timed <= float(back[0]) or timed >= float(back[2]):
		return []
	var when: float = clampf(timed, 0.0, float(count - 1))
	var below: int = int(when)
	var above: int = mini(below + 1, count - 1)
	var share: float = 1.0 if when <= float(back[1]) \
			else (float(back[2]) - when) / (float(back[2]) - float(back[1]))
	var found: Array = []
	for k: int in WIDE:
		found.append(lerpf(float(rows[below * WIDE + k]), float(rows[above * WIDE + k]),
				when - float(below)))
	found.append(share)
	return found
