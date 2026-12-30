# What a blow does to the camera, worked out from its age in ticks alone, so
# that the same blow moves the view the same way however often it is drawn.
extends RefCounted

## Ticks a knock lasts past the freeze of its blow.
const PAST: float = 6.0
## Ticks to step closer, and to go back.
const IN: float = 2.0
const BACK: float = 12.0
## [meters moved, degrees turned] at the first kick, by the blow's tier.
# The two of a pair move the middle of the picture alike.
const KNOCK: Dictionary = {"heavy": [0.043, 0.36], "counter": [0.043, 0.36],
		"launch": [0.055, 0.46], "slam": [0.09, 0.75], "last": [0.055, 0.46]}
## How fast the kick dies away after its first. A launcher's dies sooner: its tall
## thin burst, swung to and fro, counted as a flash more.
const FALL: float = 1.5
const FALL_BY: Dictionary = {"launch": 3.0}
## The share of the way to the fighters that the camera comes closer.
const STEP: Dictionary = {"counter": 0.05, "launch": 0.06, "slam": 0.06, "last": 0.08}


## The knock on screen, at most 1 long: along way at first, then settling round
## it. hold is the blow's freeze in ticks, fall how fast it dies away.
static func knock(age: float, hold: float, seed: float, way: Vector2,
		fall: float = FALL) -> Vector2:
	var life: float = hold + PAST
	if age < 0.0 or age >= life:
		return Vector2.ZERO
	var left: float = pow(1.0 - age / life, fall)
	var across := Vector2(-way.y, way.x)
	var along: float = cos(age * PI * 0.36)
	var aside: float = sin(age * 1.7) * sin(seed * 12.9 + age * 1.1) * 0.45
	return (way * along + across * aside).limit_length(1.0) * left


## How far the step closer has got, 0 to 1.
static func step(age: float, hold: float) -> float:
	if age < 0.0:
		return 0.0
	var stays: float = maxf(hold, IN)
	if age <= stays:
		return smoothstep(0.0, 1.0, (age + 1.0) / IN)
	return 1.0 - smoothstep(0.0, 1.0, (age - stays) / BACK)
