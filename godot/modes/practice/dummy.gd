# What the practice dummy does when no recording plays. It returns player 2's
# word in screen directions. A dummy that blocks may look at the attack as it is:
# it is a training target, not an opponent.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Actions := preload("res://sim/actions.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Computer := preload("res://modes/computer/computer.gd")

const KINDS: Array[String] = ["stand", "block", "after_hit", "duck", "jump", "step_up",
	"step_down", "easy", "normal", "hard"]
const TITLES: Array[String] = ["Stand", "Block everything", "Block after the first hit", "Duck",
	"Jump", "Sidestep up", "Sidestep down", "Computer: Easy", "Computer: Normal", "Computer: Hard"]
## Ticks without being attacked before a dummy that was hit lowers its guard.
const ARMED: int = 60

var kind: String = "stand"
var _computer: Computer
var _armed: int = 0
var _health: int = 0


func use(next: String, rules: Dictionary) -> void:
	kind = next
	reset(rules)


func reset(rules: Dictionary) -> void:
	_armed = 0
	_health = 0
	_computer = Computer.new(rules, kind, Time.get_ticks_usec(), 1) \
			if kind in ["easy", "normal", "hard"] else null


func word(state: Dictionary, rules: Dictionary) -> int:
	if _computer != null:
		return _computer.word(state)
	var me: Dictionary = state.fighters[1]
	var hurt: bool = int(me.health) < _health
	_health = me.health
	match kind:
		"block":
			return _guard(state, rules)
		"after_hit":
			if hurt or me.action == Reactions.STAGGER or Reactions.is_down(me.action) \
					or me.action == Reactions.LAUNCHED:
				_armed = ARMED
			elif state.fighters[0].attack == "":
				_armed = maxi(_armed - 1, 0)
			return _guard(state, rules) if _armed > 0 else 0
		"duck":
			return InputWord.GUARD | InputWord.DOWN
		"jump":
			return InputWord.JUMP if int(state.tick) % 45 < 2 else 0
		"step_up":
			return InputWord.UP if int(state.tick) % 45 < 2 else 0
		"step_down":
			return InputWord.DOWN if int(state.tick) % 45 < 2 else 0
	return 0


# Low guard against a low attack, and standing guard against everything else.
static func _guard(state: Dictionary, rules: Dictionary) -> int:
	var attacker: Dictionary = state.fighters[0]
	if attacker.attack != "" and Attacks.move_of(attacker, rules).height == "low":
		return InputWord.GUARD | InputWord.DOWN
	return InputWord.GUARD
