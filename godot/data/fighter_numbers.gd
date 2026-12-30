# Each fighter's own numbers from fighters/<name>.json: health, and percentages of
# the shared values. Speeds and distances are worked out here, once, before the
# fight, rounded to the nearest whole number with halves away from zero. Damage
# keeps its percentage, which the simulation applies once to each blow.
extends RefCounted

const Fx := preload("res://sim/fx.gd")

const LEAST: int = 50
const MOST: int = 200
const LEAST_HEALTH: int = 100
## Also keeps time up's cross-multiplying well inside a whole number.
const MOST_HEALTH: int = 5000
## Which shared movement numbers each percentage changes.
const SCALED: Dictionary = {
	"walk_percent": ["step_units"],
	"dash_percent": ["dash_distance", "dash_open_units", "dash_cap"],
	"run_percent": ["run_toward_speed", "run_side_speed", "run_away_speed"],
	"jump_height_percent": ["jump_peak"],
	"jump_length_percent": ["jump_toward_speed", "jump_away_speed"],
}


## The fields a fighter's file adds to its name and height.
static func schema() -> Dictionary:
	var fields: Dictionary = {"health": TYPE_INT, "damage_percent": TYPE_INT}
	for percent: String in SCALED:
		fields[percent] = TYPE_INT
	return fields


## Gives every fighter in rules its own "movement". Returns "" or the first bad number.
static func apply(rules: Dictionary) -> String:
	for fighter: Dictionary in rules.fighters:
		if int(fighter.health) < LEAST_HEALTH or int(fighter.health) > MOST_HEALTH:
			return "%s: health must be from %d to %d" % [fighter.name, LEAST_HEALTH, MOST_HEALTH]
		for percent: String in schema():
			if percent != "health" and (int(fighter[percent]) < LEAST or int(fighter[percent]) > MOST):
				return "%s: %s must be from %d to %d" % [fighter.name, percent, LEAST, MOST]
		var movement: Dictionary = (rules.movement as Dictionary).duplicate(true)
		for percent: String in SCALED:
			for field: String in SCALED[percent]:
				movement[field] = _scaled(movement[field], int(fighter[percent]))
		fighter["movement"] = movement
	return ""


static func _scaled(value: Variant, percent: int) -> Variant:
	if value is Array:
		return (value as Array).map(func(each: int) -> int: return Fx.div_round(each * percent, 100))
	return Fx.div_round(int(value) * percent, 100)
