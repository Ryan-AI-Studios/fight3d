# How far each action carries a fighter in one tick, and turning to face.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const Intent := preload("res://sim/intent.gd")
const Actions := preload("res://sim/actions.gd")
const Motion := preload("res://sim/motion.gd")
const Dash := preload("res://sim/dash.gd")
const Perch := preload("res://sim/perch.gd")
const FalseStep := preload("res://sim/false_step.gd")
const EchoCast := preload("res://sim/echo_cast.gd")


## Sets vx, vy and vz from the action. Positions are not changed here.
static func set_velocity(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> void:
	var movement: Dictionary = rules.fighters[int(fighter.who)].movement
	var tick: int = fighter.action_tick
	var height: int = 0
	var distance: int = 0
	var held: int = fighter.move
	match String(fighter.action):
		Actions.DASH:
			distance = Dash.travel(fighter, movement)
		Actions.STEP:
			if Dash.plain(held):
				distance = Dash.opening(fighter, movement)
			else:
				var units: Array = movement.step_units
				distance = Fx.div_round(int(units[tick - 1]) * _step_percent(movement, held), 100)
		Actions.RUN:
			distance = _run_speed(movement, held)
		Actions.AIR:
			height = jump_height(movement, tick)
			if tick > 1:
				# The flight keeps the speed it took off with, apart from any push.
				fighter.vx = fighter.leap_x
				fighter.vy = height - int(fighter.y)
				fighter.vz = fighter.leap_z
				Motion.add_push(fighter)
				return
			# Sideways goes at the away speed, a diagonal between its two.
			held = int(fighter.held) & Intent.DIRECTIONS
			if held != 0:
				distance = _blend(held, movement.jump_toward_speed, movement.jump_away_speed,
						movement.jump_away_speed)
		FalseStep.ACTION:
			var now: Array[int] = FalseStep.at(fighter, rules, tick)
			var last: Array[int] = FalseStep.at(fighter, rules, tick - 1)
			fighter.vx = now[0] - last[0]
			fighter.vy = -int(fighter.y)
			fighter.vz = now[1] - last[1]
			Motion.add_push(fighter)
			return
		EchoCast.ACTION:
			# Away from the opponent, and clear of where the copy stands.
			var back: Array[int] = Fx.rotate(EchoCast.hop(fighter, rules), 0,
					angle_to(fighter, opponent))
			fighter.vx = -back[0]
			fighter.vy = -int(fighter.y)
			fighter.vz = -back[1]
			Motion.add_push(fighter)
			return
		_:
			if Motion.set_velocity(fighter, opponent, rules):
				return
	var velocity: Array[int] = [0, 0]
	if distance != 0:
		var toward: int = angle_to(fighter, opponent)
		velocity = Fx.rotate(distance, 0, Intent.heading(held, toward, fighter.up_side))
	fighter.vx = velocity[0]
	fighter.vy = height - int(fighter.y)
	fighter.vz = velocity[1]
	if fighter.action == Actions.AIR:
		fighter.leap_x = velocity[0]
		fighter.leap_z = velocity[1]
	Motion.add_push(fighter)


## Height on a tick of the flight, a parabola that reaches the peak exactly.
static func jump_height(movement: Dictionary, tick: int) -> int:
	var span: int = int(movement.air_ticks) + 1
	var half: int = span >> 1
	return Fx.div_round(int(movement.jump_peak) * tick * (span - tick), half * (span - half))


static func angle_to(fighter: Dictionary, opponent: Dictionary) -> int:
	return Fx.angle_of(int(opponent.x) - int(fighter.x), int(opponent.z) - int(fighter.z))


## Turns a free or perched fighter toward the opponent, at a limited rate.
static func face(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> void:
	if not Actions.is_free(fighter.action) \
			and not fighter.action in [Perch.ACTION, FalseStep.ACTION]:
		return
	var turn: int = Fx.angle_diff(fighter.facing, angle_to(fighter, opponent))
	if turn == -Fx.HALF_TURN:
		# Directly behind: the side decides, so both fighters are treated alike.
		turn *= -int(fighter.side)
	var rate: int = rules.movement.turn_rate
	fighter.facing = (int(fighter.facing) + clampi(turn, -rate, rate)) & Fx.MASK


static func _step_percent(movement: Dictionary, held: int) -> int:
	return _blend(held, movement.step_toward_percent, movement.step_away_percent,
			movement.step_side_percent)


static func _run_speed(movement: Dictionary, held: int) -> int:
	return _blend(held, movement.run_toward_speed, movement.run_away_speed, movement.run_side_speed)


# A diagonal takes the average of its two directions.
static func _blend(held: int, toward: int, away: int, side: int) -> int:
	var along: int = toward if held & Intent.TOWARD != 0 else away
	if held & (Intent.UP | Intent.DOWN) == 0:
		return along
	if held & (Intent.TOWARD | Intent.AWAY) == 0:
		return side
	return Fx.div_round(along + side, 2)
