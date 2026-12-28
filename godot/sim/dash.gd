# Up or down on its own. It begins as one movement, and what the finger does next
# makes it either a dash, which finishes by itself, or the start of circling.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const Intent := preload("res://sim/intent.gd")


static func plain(move: int) -> bool:
	return move == Intent.UP or move == Intent.DOWN


## Gives a movement that may become a dash its distance, less what is covered.
static func start(fighter: Dictionary, movement: Dictionary, covered: int = 0) -> void:
	fighter.dash_left = maxi(int(movement.dash_distance) - covered, 0)
	fighter.dash_wait = 0


## This tick's distance of the opening, taken from the dash it may become.
static func opening(fighter: Dictionary, movement: Dictionary) -> int:
	var units: Array = movement.dash_open_units
	var distance: int = units[mini(int(fighter.action_tick), units.size()) - 1]
	fighter.dash_left = maxi(int(fighter.dash_left) - distance, 0)
	return distance


## This tick's share of what is left, by the shape of the dash.
static func travel(fighter: Dictionary, movement: Dictionary) -> int:
	var weights: Array = movement.dash_weights
	var tick: int = fighter.action_tick
	var still: int = 0
	for i: int in range(tick - 1, weights.size()):
		still += int(weights[i])
	var distance: int = mini(Fx.div_round(int(fighter.dash_left) * int(weights[tick - 1]), still),
			movement.dash_cap)
	fighter.dash_left = int(fighter.dash_left) - distance
	return distance


## Remembers a direction pressed during a dash, for the next movement.
static func remember(fighter: Dictionary, movement: Dictionary, pressed: int) -> void:
	if pressed != 0:
		fighter.dash_press = fighter.held
		fighter.dash_wait = int(movement.button_buffer_ticks) + 1
