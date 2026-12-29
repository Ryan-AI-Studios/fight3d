# The computer opponent. It only produces input words: it reads its own fighter,
# sees the other one late, and has dice of its own.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Actions := preload("res://sim/actions.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Relative := preload("res://modes/relative_words.gd")
const Levels := preload("res://modes/computer/levels.gd")
const Mind := preload("res://modes/computer/mind.gd")
const Defence := preload("res://modes/computer/defence.gd")
const Neutral := preload("res://modes/computer/neutral.gd")
const Throwing := preload("res://modes/computer/throwing.gd")
const Finishing := preload("res://modes/computer/finishing.gd")
const EnergyUse := preload("res://modes/computer/energy_use.gd")
const Stances := preload("res://modes/computer/stances.gd")
const EchoUse := preload("res://modes/computer/echo_use.gd")
const EchoCast := preload("res://sim/echo_cast.gd")
const Perch := preload("res://sim/perch.gd")
const FalseStep := preload("res://sim/false_step.gd")

var mind: Mind
var _defence: Defence
var _neutral: Neutral
var _throwing: Throwing
var _energy: EnergyUse
var _stances: Stances
var _echo: EchoUse
var _frozen: bool = false
var _staggered: bool = false
## The name of its own attack on the last tick, to notice a new one.
var _attack: String = ""
var _follow: String = ""
var _air_button: int = 0
var _air_at: int = 0
var _down_word: int = 0
var _down_after: int = 0
var _rose_at: int = -1000
var _finishing: Finishing


## level is "easy", "normal" or "hard", and who the fighter it plays, 0 or 1.
func _init(rules: Dictionary, level: String, seed_value: int, who: int) -> void:
	mind = Mind.new(rules, Levels.of(level), seed_value, who)
	_defence = Defence.new(mind)
	_neutral = Neutral.new(mind, _defence)
	_throwing = Throwing.new(mind)
	_finishing = Finishing.new(mind)
	_energy = EnergyUse.new(mind)
	_stances = Stances.new(mind)
	_echo = EchoUse.new(mind)


## Call when a new round begins.
func reset() -> void:
	mind.reset()
	_defence.reset()
	_neutral.reset()
	_throwing.reset()
	_finishing.reset()
	_energy.reset()
	_stances.reset()
	_echo.reset()
	_staggered = false
	_attack = ""
	_follow = ""
	_air_button = 0
	_down_after = 0
	_rose_at = -1000


## The input word for the tick that comes after this state. Call once for every
## tick, in order. The state is not changed.
func word(state: Dictionary) -> int:
	mind.look(state)
	_frozen = int(state.freeze) > 0
	if int(mind.me.offered) != 0:
		return Relative.to_screen(_finishing.word(), mind.me, mind.sight.seen, state.view)
	# Beaten and standing there, it presses nothing: a Jump of its own would cut
	# the winner's scene short.
	if mind.me.action == Reactions.DAZED:
		return 0
	_defence.consider()
	_energy.consider()
	_defence.deflecting = false
	_energy.deflecting = false
	var relative: int = _decide()
	if not _defence.deflecting and not _energy.deflecting:
		relative = _throwing.unslipped(relative)
	return Relative.to_screen(relative, mind.me, mind.sight.seen, state.view)


func _decide() -> int:
	var me: Dictionary = mind.me
	_notice_own_attack()
	if Reactions.is_down(me.action):
		return _on_the_floor()
	_down_after = 0
	# Held, nothing else can be done but to break it.
	var broken: int = _throwing.escape()
	if broken != 0:
		return broken
	if me.action == Reactions.STAGGER:
		_staggered = true
	elif _staggered and mind.can_act():
		_staggered = false
		_neutral.brace()
	if Reactions.is_reaction(me.action):
		return _held_by_a_hit()
	if me.action == Actions.TAKEOFF or me.action == Actions.AIR:
		return _in_the_air()
	if me.action == Attacks.ACTION:
		return _attacking()
	if me.action == Perch.ACTION:
		return _stances.perched()
	if me.action == FalseStep.ACTION:
		return _stances.stepping()
	if not mind.can_act():
		return 0
	if mind.hands.busy():
		return mind.hands.next(me, mind.rules, mind.tick)
	# Just up, a known attack is guarded before anything is tried.
	if mind.tick - _rose_at < 20 and _defence.expected() >= 0:
		return _defence.expected()
	var punish: Dictionary = _defence.opening()
	if not punish.is_empty():
		mind.hands.start(punish)
		return mind.hands.next(me, mind.rules, mind.tick)
	var shot: int = _energy.answer_shot()
	if shot > 0 and not _energy.gives_way(shot, _defence.lands_in()):
		return shot
	var guard: int = _defence.answer()
	# The opponent's copy, unless the opponent's own blow is being met.
	if guard < 0:
		var copied: int = _echo.answer()
		if copied >= 0:
			return copied
	# Nothing is pressed while waiting to deflect, unless a blow comes first.
	if guard < 0 and shot == 0:
		return 0
	if guard >= 0:
		return guard
	if shot > 0:
		return shot
	# With a copy standing, its next strike is the one the copy should have.
	var followed: int = _echo.follow()
	if followed >= 0:
		return followed
	var throwing: int = _throwing.reach()
	if throwing >= 0:
		return throwing
	var spend: Dictionary = _energy.choose()
	if not spend.is_empty():
		mind.hands.start(spend)
		return mind.hands.next(me, mind.rules, mind.tick)
	if _stances.start() or _echo.start():
		return mind.hands.next(me, mind.rules, mind.tick)
	if _jumps():
		return Relative.TOWARD | InputWord.JUMP
	return _neutral.word()


func _notice_own_attack() -> void:
	var me: Dictionary = mind.me
	if me.attack == _attack:
		return
	_attack = me.attack
	_follow = ""
	if _attack == "":
		return
	mind.hands.drop()
	mind.mine.remember(_attack)
	_neutral.rest()
	var move: Dictionary = mind.mine.moves[_attack]
	_stances.began(move)
	if not move.follow.is_empty() and mind.dice.chance(mind.level.chain_percent):
		_follow = move.follow[mind.dice.below(move.follow.size())]


# Presses the next button of a string, letting go of it first.
func _attacking() -> int:
	if mind.hands.busy():
		mind.hands.drop()
	var special: int = _stances.attacking(Attacks.move_of(mind.me, mind.rules), _frozen)
	if special != 0:
		return special
	if _follow == "" or mind.me.queued != "":
		return 0
	var button: int = InputWord.BUTTONS[mind.mine.moves[_follow].button]
	if int(mind.me.attack_tick) < 3 or int(mind.me.word) & button != 0:
		return 0
	return button


func _held_by_a_hit() -> int:
	var me: Dictionary = mind.me
	if me.action == Reactions.BLOCKSTUN:
		_neutral.blocked()
		if mind.hands.busy():
			return mind.hands.next(me, mind.rules, mind.tick)
		var answer: Dictionary = _defence.after_block()
		if not answer.is_empty():
			mind.hands.start(answer)
			return mind.hands.next(me, mind.rules, mind.tick)
		return _defence.hold()
	mind.hands.drop()
	return _defence.hold() if me.action == Reactions.STAGGER else 0


# Lies still, gets up on guard or rolls, chosen once for each fall.
func _on_the_floor() -> int:
	var me: Dictionary = mind.me
	mind.hands.drop()
	if me.action in [Reactions.RISE, Reactions.SPRING]:
		_rose_at = mind.tick
		return maxi(_defence.expected(), 0)
	if _down_after == 0:
		_down_word = InputWord.JUMP if mind.dice.chance(mind.level.spring_percent) \
				else [0, InputWord.GUARD, InputWord.UP, InputWord.DOWN][mind.dice.below(4)]
		_down_after = mind.tick + mind.dice.between(20, 45)
	return _down_word if mind.tick >= _down_after else 0


func _jumps() -> bool:
	# Looked at a few times a second, and only from where a jump arrives.
	if mind.tick % 30 != 0 or mind.distance < 14000 or mind.distance > 26000 \
			or mind.mine.air.is_empty() or int(mind.me.word) & InputWord.JUMP != 0 \
			or not mind.dice.chance(mind.level.jump_percent):
		return false
	var move: Dictionary = mind.mine.air[mind.dice.below(mind.mine.air.size())]
	_air_button = InputWord.BUTTONS[move.button]
	_air_at = mind.dice.between(4, 16)
	return true


func _in_the_air() -> int:
	var me: Dictionary = mind.me
	if _air_button != 0 and me.action == Actions.AIR and me.attack == "" \
			and int(me.action_tick) >= _air_at:
		var button: int = _air_button
		_air_button = 0
		return button
	return 0
