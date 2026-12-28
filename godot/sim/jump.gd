# The height of a jump, and the second one some rules allow in the air. Every
# number comes from the movement data.
extends RefCounted

const Fx := preload("res://sim/fx.gd")


## Height on a tick of the first flight, a parabola that reaches the peak exactly.
static func height(movement: Dictionary, tick: int) -> int:
	var span: int = int(movement.air_ticks) + 1
	var half: int = span >> 1
	return Fx.div_round(int(movement.jump_peak) * tick * (span - tick), half * (span - half))


## Height on a tick of whichever flight the fighter is in.
static func height_on(fighter: Dictionary, movement: Dictionary, tick: int) -> int:
	if int(fighter.air_jumps) == 0:
		return height(movement, tick)
	# The second rises from where it was pressed and falls under the same pull.
	var span: int = int(movement.air_ticks) + 1
	var half: int = span >> 1
	var rise: int = movement.second_jump_peak
	var ticks: int = maxi(Fx.isqrt(rise * half * (span - half) / int(movement.jump_peak)), 1)
	return maxi(int(fighter.hop_from)
			+ Fx.div_round(rise * tick * (2 * ticks - tick), ticks * ticks), 0)


## Whether the fighter comes down on this tick.
static func is_over(fighter: Dictionary, movement: Dictionary) -> bool:
	if int(fighter.air_jumps) == 0:
		return int(fighter.action_tick) >= int(movement.air_ticks)
	return height_on(fighter, movement, int(fighter.action_tick) + 1) <= 0


## Whether a pressed Jump keeps its memory: an attack is under way that ends
## while there is still a second jump to be had. total is the attack's ticks.
static func waits(fighter: Dictionary, movement: Dictionary, total: int) -> bool:
	var left: int = total - int(fighter.attack_tick)
	return int(movement.second_jump_peak) > 0 and int(fighter.air_jumps) == 0 and left > 0 \
			and left < int(movement.air_ticks) - int(fighter.action_tick)


## Whether a pressed Jump starts the second jump now.
static func can_again(fighter: Dictionary, movement: Dictionary) -> bool:
	return int(fighter.jump_buffer) > 0 and int(movement.second_jump_peak) > 0 \
			and int(fighter.air_jumps) == 0
