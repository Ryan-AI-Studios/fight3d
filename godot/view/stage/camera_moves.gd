# What a blow does to the camera, worked out from its age in ticks alone, so
# that the same blow moves the view the same way however often it is drawn.
extends RefCounted

## Ticks a knock lasts past the freeze of its blow.
const PAST: float = 6.0
## Ticks to step closer, and to go back.
const IN: float = 2.0
const BACK: float = 12.0
## [meters moved, degrees turned] at the first kick, by the blow's tier.
const KNOCK: Dictionary = {"heavy": [0.07, 0.35], "counter": [0.07, 0.35],
		"launch": [0.09, 0.45], "slam": [0.15, 0.75], "last": [0.09, 0.45]}
## The share of the way to the fighters that the camera comes closer.
const STEP: Dictionary = {"counter": 0.05, "launch": 0.06, "slam": 0.06, "last": 0.08}


## The knock on screen, at most 1 long: along way at first, then settling round
## it. hold is the blow's freeze in ticks.
static func knock(age: float, hold: float, seed: float, way: Vector2) -> Vector2:
	var life: float = hold + PAST
	if age < 0.0 or age >= life:
		return Vector2.ZERO
	var left: float = pow(1.0 - age / life, 1.5)
	var across := Vector2(-way.y, way.x)
	var along: float = cos(age * PI * 0.55)
	var aside: float = sin(age * 2.3) * sin(seed * 12.9 + age * 1.1) * 0.45
	return (way * along + across * aside).limit_length(1.0) * left


## How far the step closer has got, 0 to 1.
static func step(age: float, hold: float) -> float:
	if age < 0.0:
		return 0.0
	var stays: float = maxf(hold, IN)
	if age <= stays:
		return smoothstep(0.0, 1.0, (age + 1.0) / IN)
	return 1.0 - smoothstep(0.0, 1.0, (age - stays) / BACK)
