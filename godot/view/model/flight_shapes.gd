# The shapes of a flight, for flight.gd: tables by degrees turned and by ticks
# since a blow, and the shape of one stretch of it.
extends RefCounted

const Tumble := preload("res://sim/tumble.gd")

## The kind of a segment that began with the launch and not with a blow.
const LAUNCH: int = -1
## Ticks a blow in the air takes to change him, and the head and hands after it.
const STRUCK: float = 5.0
const HEAD_LATE: float = 2.0
## Once a blow has played out: how far a hand circles, how far a hip and a knee
## swing in degrees, how far a foot goes out and in, and how fast, in radians a
## tick. Out of the plane of the swing, so that no end ever stops to turn back.
const SWAY: float = 0.18
const SWING := Vector2(9.0, 6.0)
const ASIDE: float = 0.15
const PACE: float = 0.14
## By degrees turned: [turn, bend forward, neck, left hand, right hand]. The
## hands are upright, x ahead and z to his right.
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
## A level blow, by ticks since it landed: [tick, bend, neck, hips back, leading
## hip and knee, other hip and knee, left hand, right hand]. He snaps shut round
## it, is flung open past any rest, and goes loose.
const SNAP: Array = [6.0, 72.0, 22.0, -0.1, 100.0, 118.0, 78.0, 100.0,
		Vector3(0.55, 1.2, -0.34), Vector3(0.52, 1.1, 0.36)]
const FLUNG: Array = [12.0, -30.0, -18.0, 0.06, 34.0, 46.0, -14.0, 6.0,
		Vector3(-0.05, 1.36, -0.86), Vector3(-0.08, 1.2, 0.88)]
const LOOSE: Array = [32.0, 8.0, 12.0, -0.02, 48.0, 50.0, 12.0, 10.0,
		Vector3(0.15, 1.0, -0.7), Vector3(0.1, 0.9, 0.68)]


# The row of a table at this point, each value between its neighbours'.
static func row(table: Array, at: float) -> Array:
	var next: int = 1
	while next < table.size() - 1 and float(table[next][0]) < at:
		next += 1
	var from: Array = table[next - 1]
	var to: Array = table[next]
	var part: float = clampf((at - float(from[0])) / (float(to[0]) - float(from[0])), 0.0, 1.0)
	var row: Array = []
	for i: int in from.size():
		row.append(lerp(from[i], to[i], part))
	return row


# The shape of one stretch of the flight, so many ticks into it. turns are the
# turn of the hips, of the hands behind them, and of the left and right leg.
# hits is how many blows in the air had landed when it began.
static func of(kind: int, ticks: float, turns: Array, staff: bool, hits: int) -> Dictionary:
	var turn: float = turns[0]
	var tight: float = 1.0 if staff else 0.0
	var trunk: Array = row(TRUNK, turn)
	var hands: Array = row(TRUNK, turns[1])
	var out: Dictionary = {"bend": trunk[1], "neck": trunk[2], "back": 0.0,
			"handL": hands[3], "handR": hands[4], "wide": 0.13, "sway": 0.0, "aside": 0.0}
	var deep: float = smoothstep(36.0, 70.0, turn)
	var fold: float = 0.0
	if kind == Tumble.DOWNWARD or kind == Tumble.RISING:
		fold = smoothstep(0.0, STRUCK, ticks) * (1.0 - smoothstep(8.0, 20.0, ticks))
		out.bend = lerpf(out.bend, -8.0 if kind == Tumble.DOWNWARD else 72.0, fold)
		out.neck = lerpf(out.neck, 30.0, fold if kind == Tumble.DOWNWARD else 0.0)
		out.back = -0.08 * fold
	for side: int in 2:
		# One leg leads the other all the way.
		var lead: float = 13.0 if side == 0 else -13.0
		var legs: Array = row(LEGS, turns[2 + side])
		var hip: float = float(legs[1]) + lead + (10.0 * tight + 14.0 * fold) * deep
		var knee: float = float(legs[2]) + lead + (10.0 * tight + 10.0 * fold) * deep
		# From the launch, and after a rising blow, they open one after the other.
		if kind == LAUNCH or kind == Tumble.RISING:
			var from: float = (28.0 if side == 0 else 38.0) if kind == LAUNCH \
					else (12.0 if side == 0 else 20.0)
			var open: float = smoothstep(from, from + 20.0, ticks) * deep
			hip = lerpf(hip, 40.0 + lead, open)
			knee = lerpf(knee, 52.0 + lead, open)
		out["leg" + str(side)] = Vector2(hip, knee)
	# A rising blow's arms trail out behind the legs as they open.
	if kind == Tumble.RISING:
		var trail: float = smoothstep(14.0, 36.0, ticks)
		out.handL = (out.handL as Vector3).lerp(Vector3(-0.15, 1.15, -0.72), trail)
		out.handR = (out.handR as Vector3).lerp(Vector3(-0.2, 1.05, 0.72), trail)
	if kind == Tumble.LEVEL:
		var table: Array = [SNAP, FLUNG, [18.0] + FLUNG.slice(1), LOOSE]
		var body: Array = row(table, ticks)
		var late: Array = row(table, ticks - HEAD_LATE)
		out.bend = body[1] + 6.0 * tight
		out.neck = late[2]
		out.back = body[3]
		out.leg0 = Vector2(body[4], body[5])
		out.leg1 = Vector2(body[6], body[7])
		out.handL = late[8]
		out.handR = late[9]
		out.wide = 0.13 + 0.09 * smoothstep(6.0, 14.0, ticks)
	# Nothing holds still in the air: hands and feet go on circling.
	var loose: float = smoothstep(8.0, 14.0, ticks)
	var at: float = ticks * PACE
	out.handL += Vector3(cos(at), sin(at), 0.8 * sin(at + 0.9)) * SWAY * loose
	out.handR += Vector3(cos(at + 2.0), sin(at + 2.0), 0.8 * sin(at + 2.9)) * SWAY * loose
	out.leg0 += Vector2(sin(at), cos(at)) * SWING * loose
	out.leg1 += Vector2(sin(at + PI), cos(at + PI)) * SWING * loose
	out.aside = ASIDE * cos(at) * loose
	out.neck += 6.0 * sin(at - 1.0) * loose
	out.sway = 0.2 * sin(at - 1.5) * loose
	# The other leg leads after every other blow.
	if hits > 0 and hits % 2 == 0:
		var first: Vector2 = out.leg0
		out.leg0 = out.leg1
		out.leg1 = first
	return out
