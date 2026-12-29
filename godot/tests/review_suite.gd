# Timing cases found in review: what a press means while it waits, landing with
# a button down, a push during a jump and running past.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Strike := preload("res://tests/strike_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const Results := preload("res://sim/results.gd")
const Fx := preload("res://sim/fx.gd")

const H: int = InputWord.HORIZONTAL

var s := Strike.new()
var k: Kit = s.k


func run(t: Check) -> void:
	_buffered_direction(t)
	_landing_press(t)
	_jump_push(t)
	_run_past(t)


# Player 1 cannot act for the given ticks.
func _busy(ticks: int) -> void:
	k.reset()
	var f: Dictionary = k.fighter(0)
	f.action = "stagger"
	f.stun = ticks


# The attack that comes out after words of [word, ticks], once free.
func _out(words: Array) -> String:
	for part: Array in words:
		k.hold(part[0], 0, part[1])
	for i: int in 40:
		if k.fighter(0).attack != "":
			break
		k.hold(0)
	return k.fighter(0).attack


func _buffered_direction(t: Check) -> void:
	# Toward on tick 1, H on tick 6, free on tick 11.
	_busy(10)
	t.equal(_out([[Kit.R, 1], [0, 4], [H, 1]]), "Crosswind",
			"a direction is judged when the button is pressed, not when it is used")
	_busy(10)
	t.equal(_out([[Kit.R, 1], [0, 9], [H, 1]]), "First Wind", "too old when the button was pressed")
	_busy(10)
	t.equal(_out([[0, 5], [H, 1], [0, 1], [Kit.R, 1]]), "First Wind",
			"a direction pressed after the button does not change the attack")
	# Buffers stand still in a freeze while ticks run on.
	k.reset()
	k.state.freeze = 9
	t.equal(_out([[Kit.D, 1], [0, 3], [H, 1]]), "Reed Cutter", "pressed during a freeze")


func _landing_press(t: Check) -> void:
	k.reset()
	k.hold(Kit.J)
	k.hold(0, 0, 3)
	while int(k.fighter(0).action_tick) < int(k.rules.movement.air_ticks) \
			or k.fighter(0).action != "air":
		k.hold(0)
	var facing: int = k.fighter(0).facing
	k.hold(H)
	t.equal([k.fighter(0).action, k.fighter(0).attack, k.fighter(0).stun], ["land", "", 4],
			"a button on the landing tick does not start an air attack")
	t.equal(k.fighter(0).facing, facing, "or turn the fighter")
	k.hold(0, 0, 4)
	t.equal(k.fighter(0).attack, "First Wind", "it comes out on the ground after a normal landing")


func _jump_push(t: Check) -> void:
	k.reset()
	k.hold(Kit.J | Kit.R)
	k.hold(Kit.R, 0, 6)
	var f: Dictionary = k.fighter(0)
	var leap: int = f.vx
	f.push_left = 3000
	f.push_dir = 0
	f.push_ticks = 3
	var seen: Array = []
	for i: int in 4:
		k.hold(0)
		seen.append(int(k.fighter(0).vx) - leap)
	t.equal(seen, [1000, 1000, 1000, 0], "a push in the air adds its share once, and then stops")


func _run_past(t: Check) -> void:
	var combat: Dictionary = k.rules.combat
	var here: Dictionary = {"x": 0, "z": 0, "facing": 1024, "action": "idle"}
	var there: Dictionary = here.duplicate()
	var attacker: Dictionary = here.duplicate()
	Results._run_past(attacker, there, combat)
	t.equal([attacker.push_dir, attacker.push_left],
			[1024, int(combat.stagger_push) + int(combat.run_past_gap)],
			"on the same spot, run past the way it faces")
	there.action = "launched"
	there.x = 10000
	# High enough to be up all the while he runs.
	there.merge({"y": 20000, "rise": 0, "gravity": 40, "air_hits": 1}, true)
	Results._run_past(attacker, there, combat)
	t.equal(attacker.push_left,
			10000 + int(combat.air_drift_speed) * int(combat.run_past_ticks) + int(combat.run_past_gap),
			"past where a launched target will have drifted to")
