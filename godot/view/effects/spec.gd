# One event, read once into typed values. Missing or wrong-typed fields get a
# safe default, so a half-filled event still plays.
extends RefCounted

const Look := preload("res://view/effects/look.gd")

var kind: String = ""
var at: Vector3 = Vector3.ZERO
var direction: Vector3 = Vector3.RIGHT
var strength: float = 0.5
var style: int = 0
var color: Color
## The second color of a meeting of two.
var other: Color = Color.WHITE
var who: int = 0
var duration: float = -1.0
var length: float = 8.0
var speed: float = 9.0
## Where the one being hit stands, when the event says so.
var target: Vector3 = Vector3.INF
## True when the one struck is dressed in stone, which gives paler dust.
var stone: bool = false
## A beam's true hit width in meters.
var width: float = 0.3
## False leaves out the flash of an event that shares its contact with another.
var flash: bool = true
## True draws the contact as reduced flash does, whatever the setting.
var calm: bool = false
## The dust of a dash, which is no landing.
var dash: bool = false
## True for a blow on one who was already struck in this flight.
var again: bool = false


static func read(event: Dictionary) -> RefCounted:
	var spec: RefCounted = new()
	var name_value: Variant = event.get("kind", "")
	if name_value is String or name_value is StringName:
		spec.kind = String(name_value)
	spec.at = _vector(event.get("position"), Vector3.ZERO)
	var direction: Vector3 = _vector(event.get("direction"), Vector3.RIGHT)
	spec.direction = direction.normalized() if direction.length_squared() > 0.0001 else Vector3.RIGHT
	spec.strength = clampf(_number(event.get("strength"), 0.5), 0.0, 1.0)
	spec.style = Look.style_of(event.get("style", 0))
	var color: Variant = event.get("color")
	spec.color = color if color is Color else Look.SIGNATURES[spec.style]
	var second: Variant = event.get("other")
	spec.other = second if second is Color else spec.color
	spec.who = int(_number(event.get("who"), 0.0))
	spec.duration = _number(event.get("duration"), -1.0)
	spec.length = maxf(_number(event.get("length"), 8.0), 0.1)
	spec.speed = _number(event.get("speed"), 9.0)
	spec.target = _vector(event.get("target"), Vector3.INF)
	spec.flash = event.get("flash") != false
	spec.calm = event.get("calm") == true
	spec.dash = event.get("dash") == true
	spec.again = event.get("again") == true
	spec.stone = event.get("stone") == true
	spec.width = clampf(_number(event.get("width"), 0.3), 0.05, 2.0)
	return spec


## Infinity and not-a-number would spread into positions and sizes.
static func _number(value: Variant, fallback: float) -> float:
	if value is int or value is float:
		var number: float = value
		return number if is_finite(number) else fallback
	return fallback


static func _vector(value: Variant, fallback: Vector3) -> Vector3:
	if value is Vector3 and (value as Vector3).is_finite():
		return value
	return fallback
