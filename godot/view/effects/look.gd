# Shared choices: the three styles, their default signature colors, the quality
# levels and the two reserved colors.
extends RefCounted

enum Style { ANIME, DONGHUA, MANHWA }
enum Quality { LOW, MEDIUM, HIGH }

const STYLE_NAMES: Array[String] = ["anime", "donghua", "manhwa"]
## Cobalt and jade belong to the first two fighters; violet stands in for the third.
const SIGNATURES: Array[Color] = [Color(0.12, 0.36, 1.0), Color(0.04, 0.8, 0.52), Color(0.55, 0.2, 1.0)]
## Gold is only ever a successful Deflect. Red is kept for unblockable attacks.
const DEFLECT_GOLD := Color(1.0, 0.68, 0.08)

## Per quality level: share of sparks drawn, hit lights, screen ripple, glow levels.
const SPARKS: Array[float] = [0.4, 0.7, 1.0]
const LIGHTS: Array[bool] = [false, true, true]
const RIPPLE: Array[bool] = [false, true, true]
const GLOW_LEVELS: Array = [[1, 3], [0, 2, 3], [0, 1, 2, 3, 4]]


## Accepts the name or the number; anything else is anime.
static func style_of(value: Variant) -> int:
	if value is int and value >= 0 and value < STYLE_NAMES.size():
		return value
	if value is String or value is StringName:
		return maxi(STYLE_NAMES.find(String(value)), 0)
	return Style.ANIME
