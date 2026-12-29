# A roll round to the opponent's side. The path is fixed as it starts: straight
# to the circle that two bodies touching make, then along it, never through.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const InputWord := preload("res://sim/input_word.gd")
const Perch := preload("res://sim/perch.gd")

const ACTION: String = "false_step"
## A circle's circumference over its radius, as a fraction.
const ROUND: int = 710
const ROUND_PER: int = 113


static func of(fighter: Dictionary, rules: Dictionary) -> Dictionary:
	return rules.fighters[fighter.who].get("false_step", {})


## Starts to the fighter's own left, or to the right if the wall is in the way.
static func begin(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> void:
	var dx: int = int(fighter.x) - int(opponent.x)
	var dz: int = int(fighter.z) - int(opponent.z)
	fighter.action = ACTION
	fighter.action_tick = 1
	fighter.roll_x = opponent.x
	fighter.roll_z = opponent.z
	fighter.roll_from = Fx.angle_of(dx, dz)
	fighter.roll_far = Fx.isqrt(dx * dx + dz * dz)
	fighter.facing = Fx.angle_of(-dx, -dz)
	fighter.roll_side = 1
	if not _inside(at(fighter, rules, int(of(fighter, rules).ticks)), rules):
		fighter.roll_side = -1
		if not _inside(at(fighter, rules, int(of(fighter, rules).ticks)), rules):
			fighter.roll_side = 1


## Where the path is after this many of its ticks, as [x, z].
static func at(fighter: Dictionary, rules: Dictionary, tick: int) -> Array[int]:
	var stance: Dictionary = of(fighter, rules)
	var ring: int = 2 * int(rules.movement.body_radius)
	var far: int = maxi(int(fighter.roll_far), ring)
	var side: int = fighter.roll_side
	var straight: int = Fx.isqrt(far * far - ring * ring)
	# The angle round the circle at which the straight part meets it.
	var meet: int = Fx.angle_of(ring, straight)
	var arc: int = Fx.div_round(ring * maxi(Fx.QUARTER_TURN - meet, 0) * ROUND, Fx.TURN * ROUND_PER)
	var length: int = mini(straight + arc, int(stance.reach))
	var gone: int = Fx.div_round(length * tick, int(stance.ticks))
	var point: Array[int] = []
	if gone < straight:
		var to: Array[int] = Fx.rotate(ring, 0, int(fighter.roll_from) + side * meet)
		point = Fx.rotate(far, 0, fighter.roll_from)
		point[0] += Fx.div_round((to[0] - point[0]) * gone, straight)
		point[1] += Fx.div_round((to[1] - point[1]) * gone, straight)
	else:
		var turned: int = meet + Fx.div_round((gone - straight) * Fx.TURN * ROUND_PER, ring * ROUND)
		point = Fx.rotate(ring, 0, int(fighter.roll_from) + side * turned)
	return [int(fighter.roll_x) + point[0], int(fighter.roll_z) + point[1]]


## Moves the roll on by one tick. Returns false once the fighter is free. Kick
## still held at the end climbs straight into Perch.
static func advance(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> bool:
	if int(fighter.action_tick) < int(of(fighter, rules).ticks):
		fighter.action_tick = int(fighter.action_tick) + 1
		return true
	if int(fighter.word) & InputWord.KICK != 0 and not Perch.of(fighter, rules).is_empty():
		Perch.begin(fighter, opponent)
		return true
	return false


static func _inside(point: Array[int], rules: Dictionary) -> bool:
	var limit: int = int(rules.arena.radius) - int(rules.movement.body_radius)
	return point[0] * point[0] + point[1] * point[1] <= limit * limit
