# The one bar: what fills it, what it pays for, and the little an Energy Attack
# still does through a guard.
extends RefCounted

const Fx := preload("res://sim/fx.gd")


static func full(combat: Dictionary) -> int:
	return int(combat.energy_segment) * int(combat.energy_segments)


static func gain(fighter: Dictionary, combat: Dictionary, amount: int) -> void:
	fighter.energy = mini(int(fighter.energy) + amount, full(combat))


static func landed(attacker: Dictionary, target: Dictionary, combat: Dictionary) -> void:
	gain(attacker, combat, combat.energy_hit)
	gain(target, combat, combat.energy_hurt)


## A share of a blocked Energy Attack gets through, but never the last of anyone.
static func chip(target: Dictionary, combat: Dictionary, damage: int, power: int) -> void:
	if int(target.health) > 0:
		target.health = maxi(int(target.health)
				- maxi(Fx.div_round(damage * int(combat.energy_chip_percent) * power, 10000),
						int(damage > 0 and int(combat.energy_chip_percent) > 0)), 1)
