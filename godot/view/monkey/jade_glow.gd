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
## Ticks to ease over.
const EASE: float = 20.0

var paint: StandardMaterial3D = Shapes.material(DARK, 0.01)
var _shown: float = 0.0
var _at: int = -1


func show(fighter: Dictionary, rules: Dictionary) -> void:
	var move: Dictionary = {} if fighter.attack == "" \
			else rules.fighters[fighter.who].moves[fighter.attack]
	var wanted: float = FULL_BAR * clampf(float(fighter.get("energy", 0))
			/ Energy.full(rules.combat), 0.0, 1.0)
	if not move.is_empty() and (int(move.energy) != 0 or int(move.ultimate) != 0):
		wanted = 1.0
	# By the clock: a pose is given no tick, and this is only for the eye.
	var now: int = Time.get_ticks_msec()
	_shown = wanted if _at < 0 else move_toward(_shown, wanted, (now - _at) / 1000.0 * 60.0 / EASE)
	_at = now
	paint.albedo_color = DARK.lerp(LIT, _shown)
	paint.emission = paint.albedo_color
	paint.emission_energy_multiplier = MOVE * _shown
