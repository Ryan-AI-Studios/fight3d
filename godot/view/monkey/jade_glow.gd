# The jade of the staff fighter's stand-in: dark with an empty bar, brighter as
# it fills, and full only while he makes a move of Energy.
extends RefCounted

const Shapes := preload("res://view/shapes.gd")
const Energy := preload("res://sim/energy.gd")

const DARK := Color(0.07, 0.3, 0.22)
const LIT := Color(0.2, 0.85, 0.6)
## Glow during a move, and the share of it a full bar alone reaches.
const MOVE: float = 1.5
const FULL_BAR: float = 0.4
## Seconds to ease over.
const EASE: float = 1.0 / 3.0

var paint: StandardMaterial3D = Shapes.material(DARK, 0.01)
## 0 dark to 1 as bright as in a move of Energy; a finished model takes it too.
var level: float = 0.0
var _lit: bool = false


func show(fighter: Dictionary, rules: Dictionary, seconds: float) -> void:
	var move: Dictionary = {} if fighter.attack == "" \
			else rules.fighters[fighter.who].moves[fighter.attack]
	var wanted: float = FULL_BAR * clampf(float(fighter.get("energy", 0))
			/ Energy.full(rules.combat), 0.0, 1.0)
	if not move.is_empty() and (int(move.energy) != 0 or int(move.ultimate) != 0):
		wanted = 1.0
	# The first look is what it is; after that it eases.
	level = move_toward(level, wanted, seconds / EASE) if _lit else wanted
	_lit = true
	paint.albedo_color = DARK.lerp(LIT, level)
	paint.emission = paint.albedo_color
	paint.emission_energy_multiplier = MOVE * level
