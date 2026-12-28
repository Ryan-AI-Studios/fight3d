# How attacks and reactions carry a fighter in one tick, and how far a hit
# pushes. Positions are not changed here.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const Intent := preload("res://sim/intent.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")


## Sets the velocity of an attack or a reaction. Returns false for other actions.
static func set_velocity(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> bool:
	var action: String = fighter.action
	if action != Attacks.ACTION and not Reactions.is_reaction(action):
		return false
	var velocity: Array[int] = [0, 0]
	var up: int = -int(fighter.y)
	match action:
		Attacks.ACTION:
			var move: Dictionary = Attacks.move_of(fighter, rules)
			_turn(fighter, opponent, rules, move)
			velocity = _travel(fighter, move)
			up = _hop(fighter, rules, move) - int(fighter.y)
		Reactions.LAUNCHED:
			up = maxi(int(fighter.rise), -int(fighter.y))
			fighter.rise = int(fighter.rise) - int(fighter.gravity)
		Reactions.FALL:
			# Comes down evenly over what is left of the fall.
			var left: int = int(rules.combat.fall_ticks) - int(fighter.action_tick) + 1
			up = -Fx.div_round(int(fighter.y), maxi(left, 1))
		Reactions.LIE:
			if int(fighter.action_tick) < 1:
				up = -Fx.div_round(int(fighter.y), maxi(1 - int(fighter.action_tick), 1))
		Reactions.ROLL:
			velocity = _roll(fighter, opponent, rules)
		Reactions.STAGGER:
			# Deflected in the air, it falls as a launched fighter would.
			if int(fighter.y) > 0 and int(fighter.parried) != 0:
				up = maxi(int(fighter.rise), -int(fighter.y))
				fighter.rise = int(fighter.rise) - int(fighter.gravity)
	fighter.vx = velocity[0]
	fighter.vy = up
	fighter.vz = velocity[1]
	add_push(fighter)
	return true


## Adds this tick's share of a push. The shares add up to exactly the distance.
static func add_push(fighter: Dictionary) -> void:
	fighter.pass_ticks = maxi(int(fighter.pass_ticks) - 1, 0)
	if int(fighter.push_ticks) <= 0:
		return
	var part: int = Fx.div_round(int(fighter.push_left), int(fighter.push_ticks))
	var step: Array[int] = Fx.rotate(part, 0, fighter.push_dir)
	fighter.vx = int(fighter.vx) + step[0]
	fighter.vz = int(fighter.vz) + step[1]
	fighter.push_left = int(fighter.push_left) - part
	fighter.push_ticks = int(fighter.push_ticks) - 1


# Horizontals and kicks follow the opponent for the first third of their start.
# Verticals are locked from tick 1.
static func _turn(fighter: Dictionary, opponent: Dictionary, rules: Dictionary,
		move: Dictionary) -> void:
	if move.kind == "vertical":
		return
	# A beam keeps its aim until shortly before it fires.
	if move.kind == "beam":
		if int(fighter.attack_tick) > int(move.start) - int(rules.combat.beam_lock_ticks):
			return
	elif int(fighter.attack_tick) * 3 > int(move.start):
		return
	var dx: int = int(opponent.x) - int(fighter.x)
	var dz: int = int(opponent.z) - int(fighter.z)
	var turn: int = Fx.angle_diff(fighter.facing, Fx.angle_of(dx, dz))
	if turn == -Fx.HALF_TURN:
		turn *= -int(fighter.side)
	var rate: int = rules.combat.attack_turn_rate
	fighter.facing = (int(fighter.facing) + clampi(turn, -rate, rate)) & Fx.MASK


# The distance to cover before the hit, spread over the start ticks.
static func _travel(fighter: Dictionary, move: Dictionary) -> Array[int]:
	var tick: int = fighter.attack_tick
	var start: int = move.start
	if tick > start:
		return [0, 0]
	var travel: int = move.travel
	var part: int = Fx.div_round(travel * tick, start) - Fx.div_round(travel * (tick - 1), start)
	return Fx.rotate(part, 0, fighter.facing)


# Up attacks leave the ground until their last live tick.
static func _hop(fighter: Dictionary, rules: Dictionary, move: Dictionary) -> int:
	var tick: int = fighter.attack_tick
	if move.direction != "up" or tick < int(rules.combat.up_off_ground_from) \
			or tick > int(move.start) + int(move.live) - 1:
		return 0
	return rules.combat.up_height


static func _roll(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> Array[int]:
	var ticks: int = rules.combat.roll_ticks
	var distance: int = rules.combat.roll_distance
	var tick: int = fighter.action_tick
	var part: int = Fx.div_round(distance * tick, ticks) - Fx.div_round(distance * (tick - 1), ticks)
	var toward: int = Fx.angle_of(int(opponent.x) - int(fighter.x), int(opponent.z) - int(fighter.z))
	return Fx.rotate(part, 0, Intent.heading(fighter.move, toward, fighter.up_side))
