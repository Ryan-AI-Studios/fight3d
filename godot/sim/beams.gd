# What two beams do to each other. All else about a beam is an attack's.
extends RefCounted

const Attacks := preload("res://sim/attacks.gd")
const Contact := preload("res://sim/contact.gd")
const Events := preload("res://sim/events.gd")
const Fx := preload("res://sim/fx.gd")


## Beams that are live together and aimed at each other both go out.
static func clash(state: Dictionary, rules: Dictionary, tick: int, events: Array) -> void:
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		var other: Dictionary = state.fighters[1 - i]
		if not _ready(fighter, rules) or not _reaches(fighter, other, rules):
			return
	for i: int in 2:
		state.fighters[i].hit = 1
	var first: Array = Events.place(state.fighters[0])
	var second: Array = Events.place(state.fighters[1])
	var middle: Array = []
	for axis: int in 3:
		middle.append(Fx.div_round(int(first[axis]) + int(second[axis]), 2))
	Events.emit(events, tick, "beam_clash", 0, middle)


static func _ready(fighter: Dictionary, rules: Dictionary) -> bool:
	return fighter.attack != "" and Attacks.move_of(fighter, rules).kind == "beam" \
			and int(fighter.hit) == 0 and Contact.is_live(fighter, rules)


static func _reaches(fighter: Dictionary, other: Dictionary, rules: Dictionary) -> bool:
	return Contact.touches(fighter, other, rules, Attacks.move_of(fighter, rules))
