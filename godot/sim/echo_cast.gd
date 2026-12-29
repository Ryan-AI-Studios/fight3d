# Casting the stone copy: what it costs and how long he is held by it. The copy
# itself is in stone_echo.gd.
extends RefCounted

const Fx := preload("res://sim/fx.gd")

const ACTION: String = "stone_echo"


static func of(fighter: Dictionary, rules: Dictionary) -> Dictionary:
	return rules.fighters[fighter.who].get("stone_echo", {})


static func pays(fighter: Dictionary, rules: Dictionary) -> bool:
	return int(fighter.energy) >= _cost(fighter, rules)


static func _cost(fighter: Dictionary, rules: Dictionary) -> int:
	return int(of(fighter, rules).cost) * int(rules.combat.energy_segment)


## Starts to cast, facing the opponent. The bar must pay.
static func begin(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> void:
	fighter.energy = int(fighter.energy) - _cost(fighter, rules)
	fighter.action = ACTION
	fighter.action_tick = 1
	var dx: int = int(opponent.x) - int(fighter.x)
	var dz: int = int(opponent.z) - int(fighter.z)
	if dx != 0 or dz != 0:
		fighter.facing = Fx.angle_of(dx, dz)


## How far he hops back on this tick, in the recovery: quick off the mark and
## slowing to the end of it.
static func hop(fighter: Dictionary, rules: Dictionary) -> int:
	var block: Dictionary = of(fighter, rules)
	var tick: int = int(fighter.action_tick) - int(block.cast_ticks)
	return 0 if tick < 1 else _gone(block, tick) - _gone(block, tick - 1)


static func _gone(block: Dictionary, tick: int) -> int:
	var whole: int = int(block.rest_ticks)
	var left: int = whole - tick
	return Fx.div_round(int(block.hop) * (whole * whole - left * left), whole * whole)


## Moves the cast on by one tick. Returns false once the fighter is free.
static func advance(fighter: Dictionary, rules: Dictionary) -> bool:
	var block: Dictionary = of(fighter, rules)
	if int(fighter.action_tick) >= int(block.cast_ticks) + int(block.rest_ticks):
		return false
	fighter.action_tick = int(fighter.action_tick) + 1
	return true
