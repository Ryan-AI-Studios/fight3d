# Damage and counting of one combo, kept on the fighter being hit.
extends RefCounted

const Fx := preload("res://sim/fx.gd")


## Takes the health and counts the hit. Returns the damage dealt, after the
## Counter Hit bonus, the combo's scaling, the attacker's damage percentage, with
## one rounding for all three, which never rounds a blow down to nothing, and the combo's limit.
static func deal(target: Dictionary, combat: Dictionary, base: int, counter: bool,
		power: int) -> int:
	var percent: Array = combat.combo_percent
	var scale: int = percent[mini(int(target.combo_hits), percent.size() - 1)]
	var bonus: int = combat.counter_damage_percent if counter else 100
	var damage: int = Fx.div_round(base * bonus * scale * power, 1000000)
	# A percentage set to nothing on purpose still gives nothing.
	if base > 0 and bonus > 0 and scale > 0:
		damage = maxi(damage, 1)
	var limit: int = combat.combo_damage_limit_energy if int(target.combo_energy) != 0 \
			else combat.combo_damage_limit
	damage = mini(damage, maxi(limit - int(target.combo_damage), 0))
	target.combo_hits = int(target.combo_hits) + 1
	target.combo_damage = int(target.combo_damage) + damage
	target.health = maxi(int(target.health) - damage, 0)
	return damage
