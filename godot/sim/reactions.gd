# What happens to a fighter that was hit: stagger, guard stun, falling, lying,
# rolling and getting up, and flying after a launch.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")
const Attacks := preload("res://sim/attacks.gd")
const Fx := preload("res://sim/fx.gd")
const Tumble := preload("res://sim/tumble.gd")

const STAGGER: String = "stagger"
const BLOCKSTUN: String = "blockstun"
const LAUNCHED: String = "launched"
const FALL: String = "fall"
const LIE: String = "lie"
const ROLL: String = "roll"
const RISE: String = "rise"
## Up off the back in one spring, on a Jump pressed as he lies.
const SPRING: String = "spring"
## Beaten and still standing, while the winner is offered the Final Stroke.
const DAZED: String = "dazed"

## What put a fighter down, in down_by; NOT_DOWN until then and once he is up.
enum { NOT_DOWN, STRIKE, LAUNCH, THROW, BEAM, ULTIMATE, FINAL, PERCH, AIR }
## The causes whose fall a fighter may crumple in.
const CRUMPLES: Array[int] = [STRIKE, BEAM]
## down_ticks stops here: long past any pose.
const COUNTED: int = 600


## Ends an attack, and what a Deflect or a throw left behind, as something new
## takes the fighter over.
static func clear(fighter: Dictionary) -> void:
	Attacks.clear(fighter)
	fighter.pass_ticks = 0
	fighter.parried = 0
	fighter.answer = 0
	fighter.counter_tick = 0
	fighter.riposte = 0
	fighter.perch = 0
	fighter.off_perch = 0
	_up(fighter)


## Says why a fighter goes down, for the one place each fall begins. Beside it,
## for drawing only and read by no rule: down_left, the hip he crumples over,
## down_ticks, how long he has been falling and lying, and down_rolled. They
## stay 0 where he does not crumple. view is state.view as he is struck.
static func put_down(fighter: Dictionary, cause: int, view: int = 0) -> void:
	_up(fighter)
	fighter.down_by = cause
	# He tips over the hip away from the camera, which is on the side of his
	# right: over the left when he faces within a quarter turn of screen right.
	# At exactly a quarter turn it is the right.
	if cause in CRUMPLES:
		fighter.down_left = int(absi(Fx.angle_diff(view, fighter.facing)) < Fx.QUARTER_TURN)


static func _up(fighter: Dictionary) -> void:
	for key: String in ["down_by", "down_left", "down_ticks", "down_rolled", "down_turn", "down_since",
			"down_twist", "down_rate"]:
		fighter[key] = 0
	fighter.reeled_by = ""
	fighter.struck_low = 0
	fighter.down_was = ""
	fighter.down_fell = 0


static func is_reaction(action: String) -> bool:
	return action in [STAGGER, BLOCKSTUN, LAUNCHED, FALL, LIE, ROLL, RISE, SPRING, DAZED]


## Nothing hits a fallen fighter until they are up.
static func is_down(action: String) -> bool:
	return action in [FALL, LIE, ROLL, RISE, SPRING, DAZED]


## Moves a reaction on by one tick. Returns the next action's name, or "" to
## stay, or "free" once the fighter may act on this tick.
static func advance(fighter: Dictionary, rules: Dictionary) -> String:
	var combat: Dictionary = rules.combat
	var tick: int = fighter.action_tick
	# Unlike action_tick, this goes on while a knocked out fighter lies.
	# After a launch it counts from the floor until he is up, for his slide.
	if int(fighter.down_by) in CRUMPLES and String(fighter.action) in [FALL, LIE] \
			or int(fighter.down_by) == LAUNCH and String(fighter.action) in [LIE, ROLL, RISE, SPRING]:
		fighter.down_ticks = mini(int(fighter.down_ticks) + 1, COUNTED)
	match String(fighter.action):
		STAGGER, BLOCKSTUN:
			if int(fighter.counter_tick) > 0:
				fighter.counter_tick = int(fighter.counter_tick) + 1
			# One deflected out of the air is not free before landing.
			if int(fighter.parried) != 0 and int(fighter.y) > 0 \
					and int(fighter.action_tick) >= int(fighter.stun):
				return ""
			var next: String = _until(fighter, int(fighter.stun), "free")
			if next == "free":
				clear(fighter)
			return next
		LAUNCHED:
			# It lands once it is on the ground and no longer rising.
			if int(fighter.y) == 0 and int(fighter.rise) < 0:
				# The turn he touched down with is the one he lies from.
				fighter.down_turn = Tumble.at(fighter)
				return LIE
			fighter.action_tick = tick + 1
			return ""
		FALL:
			return _until(fighter, int(combat.fall_ticks), LIE)
		LIE:
			# Laid down by a scene, it waits as long as a fall takes.
			if tick < 1:
				fighter.action_tick = tick + 1
				return ""
			if int(fighter.health) <= 0 and int(combat.endless) == 0:
				return ""
			# Jump comes before all. Taken here, it makes no jump afterwards.
			if int(fighter.jump_buffer) > 0:
				fighter.jump_buffer = 0
				return SPRING
			var held: int = int(fighter.held) & (Intent.UP | Intent.DOWN)
			# Down is the start of the Final Stroke's input, not a roll.
			if int(fighter.offered) != 0:
				held &= ~Intent.DOWN
			if held != 0:
				fighter.move = held
				fighter.down_rolled = int(int(fighter.down_by) in CRUMPLES)
				return ROLL
			if int(fighter.word) & InputWord.GUARD != 0:
				return RISE
			return _until(fighter, int(combat.lie_ticks), RISE)
		DAZED:
			fighter.action_tick = tick + 1
			return ""
		ROLL:
			return _until(fighter, int(combat.roll_ticks), RISE)
		RISE, SPRING:
			var length: int = combat.spring_ticks if fighter.action == SPRING else combat.rise_ticks
			var up: String = _until(fighter, length, "free")
			if up == "free":
				fighter.throw_safe = int(combat.throw_safe_ticks) + 1
				_up(fighter)
			return up
	return "free"


static func _until(fighter: Dictionary, length: int, next: String) -> String:
	if int(fighter.action_tick) >= length:
		return next
	fighter.action_tick = int(fighter.action_tick) + 1
	return ""
