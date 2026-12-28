# What the practice dummy does when no recording plays. It returns player 2's
# word in screen directions. A dummy that blocks may look at the attack as it is:
# it is a training target, not an opponent.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Fx := preload("res://sim/fx.gd")
const Actions := preload("res://sim/actions.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Throws := preload("res://sim/throws.gd")
const Relative := preload("res://modes/relative_words.gd")
const Computer := preload("res://modes/computer/computer.gd")

const KINDS: Array[String] = ["stand", "block", "after_hit", "duck", "jump", "step_up",
	"step_down", "break", "deflect", "easy", "normal", "hard"]
const TITLES: Array[String] = ["Stand", "Block everything", "Block after the first hit", "Duck",
	"Jump", "Sidestep up", "Sidestep down", "Break throws", "Deflect", "Computer: Easy", "Computer: Normal", "Computer: Hard"]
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
		"break":
			# A press each time it is held: a button only held breaks nothing.
			var pressing: bool = int(me.word) & InputWord.THROW != 0
			return InputWord.THROW if me.action == Throws.HELD and not pressing else 0
		"deflect":
			return _deflect(state, rules)
	return 0


# Presses toward with Guard just before a strike lands.
static func _deflect(state: Dictionary, rules: Dictionary) -> int:
	var attacker: Dictionary = state.fighters[0]
	var left: int = _shot_arrives(state, rules)
	if attacker.attack != "":
		var move: Dictionary = Attacks.move_of(attacker, rules)
		# A shot is met where it has flown to, not as it is thrown.
		if move.kind != "projectile":
			# Whichever is due first: a shot far off hides no blow.
			var blow: int = int(move.start) - int(attacker.attack_tick)
			if blow >= 0 and (left < 0 or blow < left):
				left = blow
	if left < 2 or left > 5:
		return 0
	return Relative.to_screen(Relative.TOWARD | InputWord.GUARD, state.fighters[1], attacker,
			state.view)


# Ticks until player 1's projectile reaches the dummy, or -1.
static func _shot_arrives(state: Dictionary, rules: Dictionary) -> int:
	var me: Dictionary = state.fighters[1]
	for shot: Dictionary in state.projectiles:
		if int(shot.who) != 0:
			continue
		var dx: int = int(me.x) - int(shot.x)
		var dz: int = int(me.z) - int(shot.z)
		if dx * int(shot.vx) + dz * int(shot.vz) <= 0:
			continue
		var speed: int = Fx.isqrt(int(shot.vx) * int(shot.vx) + int(shot.vz) * int(shot.vz))
		var move: Dictionary = rules.fighters[state.fighters[0].who].moves[shot.move]
		var near: int = int(rules.movement.body_radius) + int(move.cover)
		return maxi(Fx.isqrt(dx * dx + dz * dz) - near, 0) / speed
	return -1


# Low guard against a low attack, and standing guard against everything else.
static func _guard(state: Dictionary, rules: Dictionary) -> int:
	var attacker: Dictionary = state.fighters[0]
	if attacker.attack != "" and Attacks.move_of(attacker, rules).height == "low":
		return InputWord.GUARD | InputWord.DOWN
	return InputWord.GUARD
