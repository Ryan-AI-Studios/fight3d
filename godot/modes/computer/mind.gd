# What the parts of the computer opponent share: its level, its dice, what it has
# seen, what it can do, and this tick's picture of the fight.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const Close := preload("res://sim/close.gd")
const Actions := preload("res://sim/actions.gd")
const Reactions := preload("res://sim/reactions.gd")
const Dice := preload("res://modes/computer/dice.gd")
const Sight := preload("res://modes/computer/sight.gd")
const Repertoire := preload("res://modes/computer/repertoire.gd")
const Hands := preload("res://modes/computer/hands.gd")

var rules: Dictionary
var level: Dictionary
var who: int
var dice: Dice
var sight: Sight
var mine: Repertoire
var theirs: Repertoire
var hands := Hands.new()

## This tick: its own fighter as it is, the state's tick, and the distance to
## where the opponent was last seen.
var me: Dictionary
var tick: int = 0
var distance: int = 0
## Whether the opponent as seen is one a close strike would be given against.
var near: bool = false
## The tick at which it last lost health itself.
var hurt_at: int = 0

var _health: int = -1


func _init(match_rules: Dictionary, numbers: Dictionary, seed_value: int, player: int) -> void:
	rules = match_rules
	level = numbers
	who = player
	dice = Dice.new(seed_value)
	mine = Repertoire.new(rules, who)
	theirs = Repertoire.new(rules, 1 - who)
	reset()


## Forgets the fight so far, for a new round. The dice go on.
func reset() -> void:
	sight = Sight.new(level.reaction_ticks)
	hands.drop()
	_health = -1


func look(state: Dictionary) -> void:
	sight.observe(state, 1 - who)
	me = state.fighters[who]
	tick = state.tick
	if _health < 0:
		hurt_at = tick
		sight.hurt_at = tick
	elif int(me.health) < _health:
		hurt_at = tick
	_health = me.health
	var dx: int = int(sight.seen.x) - int(me.x)
	var dz: int = int(sight.seen.z) - int(me.z)
	distance = Fx.isqrt(dx * dx + dz * dz)
	near = Close.near(me, sight.seen, rules)


func can_act() -> bool:
	return Actions.is_free(me.action) and me.attack == ""


func running() -> bool:
	return me.action == Actions.RUN


## Ticks since either fighter was seen to be hurt.
func quiet() -> int:
	return tick - maxi(hurt_at, sight.hurt_at)


func opponent_down() -> bool:
	return Reactions.is_down(sight.seen.action)
