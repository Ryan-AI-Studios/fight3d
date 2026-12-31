# The one struck shivers through a hit's freeze: his pose stays held and the
# whole model leans to and fro along the blow, sheared so that the floor under it
# stays, dying out: the chest goes a few centimeters and the feet all but stay.
# In the air, with no feet to plant, it shifts instead. Read from the state
# alone, so that a replayed tick draws the same.
extends RefCounted

const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Units := preload("res://view/units.gd")

## Meters the chest goes to the side on the first tick.
const HEAVY: float = 0.04
const LIGHT: float = 0.015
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
	var dying: float = clampf(float(left - 1) / maxi(whole - 1, 1), 0.0, 1.0)
	return along.normalized() * side * (HEAVY if heavy else LIGHT) * dying


## The shiver as a motion in the world over where he stands. place is that, and
## chest is his chest's height.
static func motion(by: Vector3, place: Transform3D, chest: float) -> Transform3D:
	if by == Vector3.ZERO:
		return Transform3D.IDENTITY
	if place.origin.y > ALOFT:
		return Transform3D(Basis(), by)
	# Sideways in proportion to height, so that nothing on the floor moves.
	var lean: Vector3 = by / chest
	return Transform3D(Basis(Vector3.RIGHT, Vector3(lean.x, 1.0, lean.z), Vector3.BACK), Vector3.ZERO)


## Sets the model, which stands where it should, shivering as fighter i does now.
static func shake(model: Node3D, state: Dictionary, i: int, rules: Dictionary, chest: float) -> void:
	model.shaken = motion(offset(state, i, rules), model.transform, chest)
	model.transform = model.shaken * model.transform
