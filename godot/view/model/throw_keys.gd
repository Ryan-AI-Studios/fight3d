# The throws as tables: where each part is, by tick. The count runs from the
# grab, 0 to 12 in the hold and on to 32 at the end of the toss. Places are in
# meters in the throw's own frame: x toward where the held one stood, y up, z to
# the thrower's right as he began. Each throw has its own file of tables:
# THROWER's face and chest are the hips' and the chest's turn in degrees,
# negative to his own right; grip is how far each hand is on the other. THROWN's
# turn is how far he has gone over forward (negative: backward), his feet and
# hands are from his hips in his upright body (x ahead of him, y up, z to his
# right). See throw_body.gd for how they are posed.
extends RefCounted

## By the thrower and which way he throws.
const SETS: Dictionary = {
	"itsuki_back": preload("res://view/model/throw_itsuki_back.gd"),
	"itsuki_forward": preload("res://view/model/throw_itsuki_forward.gd"),
	"shihou_back": preload("res://view/model/throw_shihou_back.gd"),
	"shihou_forward": preload("res://view/model/throw_shihou_forward.gd"),
}

## The count at the start of the toss, at its end, and when the back lands.
const TOSS: float = 12.0
const END: float = 32.0
const LANDS: float = 31.0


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
