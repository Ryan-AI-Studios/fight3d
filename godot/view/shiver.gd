# The one struck shivers through a hit's freeze: his pose stays held and the
# whole model tips to and fro along the blow about the floor between his feet,
# dying out, so that the chest goes a few centimeters and the feet all but stay.
# In the air, with no feet to plant, it shifts instead. Read from the state
# alone, so that a replayed tick draws the same.
extends RefCounted

const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Units := preload("res://view/units.gd")

## Meters the chest goes to the side on the first tick.
const HEAVY: float = 0.04
const LIGHT: float = 0.015
## Meters a foot reaches past its ankle, and the most it may be tipped under the floor.
const FOOT: float = 0.12
const DIP: float = 0.01
## Height of the feet's place above which he counts as in the air.
const ALOFT: float = 0.02


## How far to the side fighter i is drawn on this state, in meters of the world.
static func offset(state: Dictionary, i: int, rules: Dictionary) -> Vector3:
	var left: int = int(state.freeze)
	var struck: Dictionary = state.fighters[i]
	# A deflected attacker is stopped, not struck.
	if left <= 0 or int(struck.action_tick) != 0 or int(struck.parried) != 0 \
			or not struck.action in [Reactions.STAGGER, Reactions.LAUNCHED, Reactions.FALL]:
		return Vector3.ZERO
	var other: Dictionary = state.fighters[1 - i]
	var heavy: bool = struck.action != Reactions.STAGGER or (other.attack != "" \
			and int(Attacks.move_of(other, rules).damage) >= int(rules.combat.heavy_damage))
	var whole: int = int(rules.combat.freeze_heavy if heavy else rules.combat.freeze_light)
	var along: Vector3 = Units.point(struck.x, 0, struck.z) - Units.point(other.x, 0, other.z)
	var side: float = 1.0 if left % 2 == 1 else -1.0
	# Nothing on the freeze's last picture.
	var dying: float = clampf(float(left - 1) / (whole - 1), 0.0, 1.0)
	return along.normalized() * side * (HEAVY if heavy else LIGHT) * dying


## The shiver as a motion in the world over where he stands. place is that, and
## ankles are in its space. chest is its height.
static func motion(by: Vector3, place: Transform3D, ankles: Array, chest: float) -> Transform3D:
	if by == Vector3.ZERO:
		return Transform3D.IDENTITY
	if place.origin.y > ALOFT:
		return Transform3D(Basis(), by)
	var feet: Array = ankles.map(func(ankle: Vector3) -> Vector3: return place * ankle)
	var between: Vector3 = ((feet[0] as Vector3) + (feet[1] as Vector3)) * 0.5
	between.y = 0.0
	var way: Vector3 = by.normalized()
	var turn := Basis(Vector3.UP.cross(way), by.length() / chest)
	# The foot the tip goes toward goes down: lifted so that it hardly does.
	var out: float = maxf(((feet[0] as Vector3) - between).dot(way),
			((feet[1] as Vector3) - between).dot(way)) + FOOT
	var lift := Vector3.UP * maxf(out * sin(by.length() / chest) - DIP, 0.0)
	return Transform3D(turn, between - turn * between + lift)


## Sets the model, which stands where it should, shivering as fighter i does now.
static func shake(model: Node3D, state: Dictionary, i: int, rules: Dictionary,
		joints: Dictionary, chest: float) -> void:
	model.shaken = motion(offset(state, i, rules), model.transform, joints.ankles, chest)
	model.transform = model.shaken * model.transform
