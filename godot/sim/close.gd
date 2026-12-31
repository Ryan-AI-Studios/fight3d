# Standing close, the plain buttons give an elbow, a short strike with the weapon
# and a knee. Everything that asks which it will be asks here.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const Reactions := preload("res://sim/reactions.gd")
const Perch := preload("res://sim/perch.gd")
# By name: actions.gd reads attacks.gd, which would read it back.
const AIR: String = "air"


## Whether the centers are this near and the other is on their feet.
static func near(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> bool:
	var dx: int = int(opponent.x) - int(fighter.x)
	var dz: int = int(opponent.z) - int(fighter.z)
	var reach: int = rules.combat.close_range
	return dx * dx + dz * dz < reach * reach and int(opponent.y) == 0 \
			and not Reactions.is_down(opponent.action) and opponent.action != Reactions.LAUNCHED \
			and opponent.action != AIR and not Perch.is_up(opponent, rules)


## The close strike this button gives this fighter, or "". letter is "H", "V" or "K".
static func named(rules: Dictionary, who: int, letter: String) -> String:
	return rules.fighters[who].close.get(letter, "")
