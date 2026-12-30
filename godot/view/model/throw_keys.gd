# The throws as tables: where each part is, by tick. The count runs from the
# grab, 0 to 12 in the hold and on to 32 at the end of the toss. Places are in
# meters in the throw's own frame: x toward where the held one stood, y up, z to
# the thrower's right as he began.
#
# Itsuki's back throw on Shihou: he steps in and turns his back under the other,
# hips first, takes him over his left hip and puts him down on his back, head
# toward his own feet. See throw_body.gd for how these are posed.
extends RefCounted

## The count at the start of the toss, at its end, and when the back lands.
const TOSS: float = 12.0
const END: float = 32.0
const LANDS: float = 31.0

# The thrower. face and chest are the hips' and the chest's turn, in degrees,
# negative to his own right. grip is how far each hand is on the other; hands
# that are not have their own place, from the hips, turned with the chest.
const THROWER: Dictionary = {
	"hips": [[0.0, Vector3(0.0, 0.92, 0.0)], [4.0, Vector3(0.11, 0.82, 0.02)],
			[8.0, Vector3(0.18, 0.74, 0.02)], [12.0, Vector3(0.26, 0.66, 0.02)],
			[15.0, Vector3(0.28, 0.77, 0.02)], [17.0, Vector3(0.26, 0.86, 0.02)],
			[20.0, Vector3(0.14, 0.85, 0.0)], [23.0, Vector3(0.02, 0.80, 0.0)],
			[27.0, Vector3(0.0, 0.73, 0.0)], [29.0, Vector3(0.0, 0.68, 0.0)],
			[30.0, Vector3(0.0, 0.68, 0.0)], [32.0, Vector3(0.0, 0.76, 0.0)],
			[38.0, Vector3(0.0, 0.92, 0.0)]],
	"face": [[0.0, 0.0], [4.0, -45.0], [8.0, -120.0], [12.0, -170.0], [15.0, -182.0],
			[18.0, -196.0], [23.0, -190.0], [27.0, -180.0], [32.0, -180.0]],
	"chest": [[0.0, 0.0], [4.0, -18.0], [8.0, -80.0], [12.0, -136.0], [15.0, -162.0],
			[18.0, -190.0], [23.0, -205.0], [27.0, -185.0], [32.0, -180.0]],
	"bend": [[0.0, 5.0], [4.0, 14.0], [8.0, 32.0], [12.0, 64.0], [15.0, 68.0], [18.0, 68.0],
			[23.0, 70.0], [27.0, 36.0], [29.0, 16.0], [30.0, 9.0], [32.0, 8.0], [38.0, 5.0]],
	"footL": [[0.0, Vector3(0.06, 0.08, -0.12)], [4.0, Vector3(0.06, 0.08, -0.12)],
			[6.0, Vector3(0.25, 0.14, 0.02)], [9.0, Vector3(0.40, 0.08, 0.20)],
			[23.0, Vector3(0.40, 0.08, 0.20)], [32.0, Vector3(-0.06, 0.08, 0.10)]],
	"footR": [[0.0, Vector3(-0.20, 0.08, 0.10)], [2.0, Vector3(0.08, 0.15, 0.08)],
			[4.0, Vector3(0.36, 0.08, -0.04)], [8.0, Vector3(0.30, 0.08, -0.14)],
			[15.0, Vector3(0.14, 0.08, -0.20)], [23.0, Vector3(0.0, 0.08, -0.22)],
			[32.0, Vector3(0.20, 0.08, -0.10)]],
	# His left hand pulls on the other's upper arm, his right takes the sash.
	"gripL": [[0.0, 0.0], [3.0, 0.0], [6.0, 1.0], [20.0, 1.0], [25.0, 0.0], [32.0, 0.0]],
	"gripR": [[0.0, 0.0], [4.0, 1.0], [15.0, 1.0], [20.0, 0.0], [32.0, 0.0]],
	"handL": [[0.0, Vector3(0.3, 0.2, -0.2)], [23.0, Vector3(0.45, 0.05, -0.2)],
			[27.0, Vector3(0.35, 0.0, -0.25)], [32.0, Vector3(0.3, 0.1, -0.15)]],
	"handR": [[0.0, Vector3(0.3, 0.1, 0.2)], [18.0, Vector3(0.2, 0.05, 0.42)],
			[23.0, Vector3(0.3, 0.0, 0.38)],
			[27.0, Vector3(0.2, -0.02, 0.35)], [32.0, Vector3(0.35, 0.1, 0.1)]],
}

# The thrown one. turn is how far he has gone over forward; the feet and hands
# are from his hips in his own upright body: x ahead of him, y up, z to his right.
const THROWN: Dictionary = {
	"hips": [[0.0, Vector3(0.62, 0.71, 0.0)], [4.0, Vector3(0.62, 0.71, 0.0)],
			[8.0, Vector3(0.60, 0.72, 0.03)], [12.0, Vector3(0.53, 0.72, 0.07)],
			[14.0, Vector3(0.52, 0.97, 0.16)], [17.0, Vector3(0.36, 1.15, 0.25)],
			[19.0, Vector3(0.05, 1.17, 0.23)], [23.0, Vector3(-0.46, 1.20, 0.16)],
			[25.0, Vector3(-0.63, 1.12, 0.13)], [27.0, Vector3(-0.80, 0.94, 0.09)],
			[29.0, Vector3(-0.94, 0.77, 0.04)], [31.0, Vector3(-1.04, 0.36, 0.0)],
			[32.0, Vector3(-1.06, 0.17, 0.0)]],
	"turn": [[0.0, 0.0], [4.0, 5.0], [8.0, 12.0], [12.0, 24.0], [15.0, 52.0], [18.0, 112.0],
			[23.0, 188.0], [27.0, 238.0], [29.0, 252.0], [31.0, 270.0], [44.0, 270.0]],
	# Forward bend of the back, then of the neck: chin down.
	"bend": [[0.0, 6.0], [2.0, 16.0], [4.0, 22.0], [8.0, 24.0], [12.0, 30.0], [15.0, 34.0],
			[19.0, 16.0], [23.0, 6.0], [27.0, 22.0], [31.0, 10.0], [36.0, 8.0], [44.0, 6.0]],
	"neck": [[0.0, 0.0], [3.0, 20.0], [8.0, 12.0], [13.0, 18.0], [18.0, -14.0],
			[23.0, 12.0], [27.0, 42.0], [31.0, 38.0], [36.0, 16.0], [44.0, 8.0]],
	# His face turned from the thrower's head toward the floor, in degrees.
	"look": [[0.0, 0.0], [8.0, 0.0], [11.0, 35.0], [15.0, 30.0], [19.0, 0.0], [44.0, 0.0]],
	# Side bend, to his left.
	"side": [[0.0, 0.0], [8.0, 6.0], [13.0, 14.0], [19.0, 14.0], [27.0, 4.0], [44.0, 0.0]],
	# How far the feet are still on the floor, where he stood.
	"plant": [[0.0, 1.0], [12.0, 1.0], [13.0, 0.4], [15.0, 0.0], [44.0, 0.0]],
	"footL": [[0.0, Vector3(0.02, -0.63, -0.12)], [12.0, Vector3(0.04, -0.60, -0.12)],
			[16.0, Vector3(0.12, -0.52, -0.13)], [20.0, Vector3(-0.08, -0.58, -0.14)],
			[24.0, Vector3(0.22, -0.54, -0.12)], [28.0, Vector3(0.40, -0.36, -0.12)],
			[31.0, Vector3(0.40, -0.38, -0.12)], [35.0, Vector3(0.03, -0.66, -0.12)],
			[44.0, Vector3(0.0, -0.66, -0.12)]],
	"footR": [[0.0, Vector3(0.0, -0.63, 0.12)], [12.0, Vector3(-0.08, -0.56, 0.12)],
			[16.0, Vector3(-0.14, -0.48, 0.14)], [20.0, Vector3(0.20, -0.44, 0.14)],
			[24.0, Vector3(-0.02, -0.60, 0.14)], [28.0, Vector3(0.34, -0.48, 0.14)],
			[31.0, Vector3(0.46, -0.28, 0.14)], [35.0, Vector3(0.22, -0.54, 0.14)],
			[44.0, Vector3(0.26, -0.48, 0.14)]],
	"handL": [[0.0, Vector3(0.25, 0.08, -0.25)], [4.0, Vector3(0.30, 0.20, -0.22)],
			[12.0, Vector3(0.34, 0.24, -0.10)], [16.0, Vector3(0.36, 0.28, -0.14)],
			[20.0, Vector3(0.18, 0.48, -0.38)], [24.0, Vector3(0.0, 0.54, -0.46)],
			[28.0, Vector3(0.22, 0.30, -0.52)], [31.0, Vector3(-0.08, 0.14, -0.56)],
			[44.0, Vector3(-0.08, 0.12, -0.56)]],
	"handR": [[0.0, Vector3(0.28, 0.12, 0.18)], [3.0, Vector3(0.16, 0.10, 0.52)], [5.0, Vector3(0.18, 0.06, 0.55)],
			[14.0, Vector3(0.10, 0.08, 0.62)], [17.0, Vector3(0.0, 0.14, 0.66)], [20.0, Vector3(0.10, 0.40, 0.55)],
			[24.0, Vector3(0.04, 0.44, 0.48)], [28.0, Vector3(0.10, 0.20, 0.48)],
			[31.0, Vector3(-0.08, 0.04, 0.42)], [44.0, Vector3(-0.08, 0.02, 0.42)]],
	# Which way his staff runs, in the throw's frame: it stays about level with
	# the way the throw goes, out on his free side, and only rocks a little.
	"staff": [[0.0, Vector3(0.6, 0.25, -0.8)], [4.0, Vector3(0.4, 0.45, -0.75)], [8.0, Vector3(0.9, -0.3, 0.25)],
			[15.0, Vector3(0.6, -0.7, 0.3)], [22.0, Vector3(0.7, -0.5, 0.1)],
			[27.0, Vector3(0.9, -0.1, -0.2)], [31.0, Vector3(1.0, 0.0, -0.25)],
			[44.0, Vector3(1.0, 0.0, -0.25)]],
}


## A track's value at this count: a smooth curve through its rows, level at its ends.
static func at(table: Dictionary, name: String, count: float) -> Variant:
	var rows: Array = table[name]
	var i: int = 0
	while i < rows.size() - 2 and count > float(rows[i + 1][0]):
		i += 1
	var from: float = rows[i][0]
	var long: float = float(rows[i + 1][0]) - from
	var part: float = clampf((count - from) / long, 0.0, 1.0)
	var first: Variant = rows[i][1]
	var second: Variant = rows[i + 1][1]
	var two: float = part * part
	var three: float = two * part
	return first * (2.0 * three - 3.0 * two + 1.0) + _slope(rows, i) * long * (three - 2.0 * two + part) \
			+ second * (-2.0 * three + 3.0 * two) + _slope(rows, i + 1) * long * (three - two)


# No slope at the ends, nor where the value turns or rests: nothing overshoots.
static func _slope(rows: Array, i: int) -> Variant:
	var here: Variant = rows[i][1]
	if i == 0 or i == rows.size() - 1:
		return here * 0.0
	var before: Variant = rows[i - 1][1]
	var after: Variant = rows[i + 1][1]
	var span: float = float(rows[i + 1][0]) - float(rows[i - 1][0])
	var slope: Variant = (after - before) / span
	if here is float:
		return 0.0 if (here - before) * (after - here) <= 0.0 else slope
	for axis: int in 3:
		if (here[axis] - before[axis]) * (after[axis] - here[axis]) <= 0.0:
			slope[axis] = 0.0
	return slope
