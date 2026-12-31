# The blow that launches a fighter off the ground folds him round the place it
# struck, and he opens out of the fold into his flight in one slow movement: the
# trunk first, from the hips up, the legs after it with the knees still bent, the
# arms and what they hold last. Opening sooner, he turned enough of the picture
# light and dark to count as flashing.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")

## Ticks until the last of him is out of the fold.
const UNFOLD: float = 38.0
## The fold by the blow's height: bend forward and neck in degrees, then hips and
## feet in hip heights, x toward the one who struck. A blow to the belly drives
## the hips back and brings the chest over it, one to the head takes chest and
## neck first, one to the legs takes the feet.
const FOLDS: Dictionary = {
	"high": [-32.0, -34.0, Vector3(0.06, 0.98, 0.0), Vector3(0.12, 0.08, 0.0)],
	"mid": [58.0, 22.0, Vector3(-0.24, 1.02, 0.0), Vector3(0.0, 0.24, 0.0)],
	"low": [24.0, 14.0, Vector3(-0.04, 0.98, 0.0), Vector3(0.46, 0.34, 0.0)],
}
## When each part starts out of the fold and is out of it, in ticks.
const HIPS := Vector2(6.0, 24.0)
const TRUNK := Vector2(6.0, 22.0)
const LEGS := Vector2(8.0, 34.0)
const ARMS := Vector2(18.0, UNFOLD)
const TRUNK_BONES: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]
const LEG_BONES: Array[String] = ["LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
		"RightUpperLeg", "RightLowerLeg", "RightFoot"]


## The shape at contact, as crumple.gd poses one. The weapon stays out in front
## and to its side, where it is seen.
static func key(blow: String, staff: bool) -> Dictionary:
	var row: Array = FOLDS[blow]
	var key: Dictionary = {"roll": 0.0, "airborne": true, "yaw": 0.0, "turn": 0.0, "toes": 14.0,
			"pitch": row[0], "neck": row[1], "hips": row[2],
			"staff": Vector3(0.55, -0.3, 0.75).normalized() if staff
					else Vector3(0.8, -0.15, 0.5).normalized()}
	for side: int in 2:
		var short: String = "L" if side == 0 else "R"
		var out: float = -1.0 if side == 0 else 1.0
		var foot: Vector3 = (row[3] as Vector3) + Vector3(0.1 * out, 0.0, 0.17 * out)
		key["foot" + short] = foot
		# Knees forward of the line from hip to foot.
		key["knee" + short] = ((row[2] as Vector3) + foot) * 0.5 + Vector3(0.3, 0.0, 0.08 * out)
		key["hand" + short] = Vector3(0.42, 0.92, 0.36 * out)
	return key


## The same after a blow in the air, which finds him still opening: from the
## shape he was in to the one that blow gives him, in ticks since it.
const AGAIN_TRUNK := Vector2(0.0, 9.0)
const AGAIN_LEGS := Vector2(1.0, 14.0)
const AGAIN_ARMS := Vector2(3.0, 18.0)


## How far the hips have left the fold's place.
static func gone(since: float) -> float:
	return smoothstep(HIPS.x, HIPS.y, since)


## Turns the bones from the fold's pose to the flight's, each part in its turn.
## Both poses are as rest.read() gives them.
static func unfold(rig: Rig, rest: RefCounted, fold: Array[Quaternion], flight: Array[Quaternion],
		since: float) -> void:
	_part_by_part(rig, rest, fold, flight, since, [ARMS, TRUNK, LEGS])


static func again(rig: Rig, rest: RefCounted, was: Array[Quaternion], now: Array[Quaternion],
		since: float) -> void:
	_part_by_part(rig, rest, was, now, since, [AGAIN_ARMS, AGAIN_TRUNK, AGAIN_LEGS])


static func _part_by_part(rig: Rig, rest: RefCounted, from: Array[Quaternion],
		to: Array[Quaternion], since: float, spans: Array) -> void:
	var parts: Array = [[spans[0], []], [spans[1], TRUNK_BONES], [spans[2], LEG_BONES]]
	var made: Array[Quaternion] = []
	for part: Array in parts:
		var span: Vector2 = part[0]
		rest.blend(rig, from, to, clampf((since - span.x) / (span.y - span.x), 0.0, 1.0))
		var turned: Array[Quaternion] = rest.read(rig)
		# The first is for every bone no later part names.
		if made.is_empty():
			made = turned
		for bone: String in part[1]:
			made[rest.index_of(bone)] = turned[rest.index_of(bone)]
	rest.blend(rig, made, made, 1.0)
