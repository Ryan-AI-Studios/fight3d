# When the computer spends Energy, and how it answers a shot it sees coming.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")
const Fx := preload("res://sim/fx.gd")
const Mind := preload("res://modes/computer/mind.gd")
const Relative := preload("res://modes/relative_words.gd")

## Ticks between two looks at whether to use a move of Energy.
const LOOK: int = 24
## Nearer than this a shot or a beam is too slow to be worth throwing.
const SHOT_FROM: int = 30000
const BEAM_FROM: int = 25000
## Ticks before a shot arrives that each answer to it is pressed.
const GUARD_LEAD: int = 14
const STEP_LEAD: int = 16
const JUMP_LEAD: int = 13
const DEFLECT_LEAD: int = 5

var _mind: Mind
var _looked: int = -LOOK
var _shot: int = 0
var _answer: String = ""
var _side: int = 0
## Some rounds it holds its segments back until the bar is full, for the Ultimate.
var _saving: bool = false


func _init(mind: Mind) -> void:
	_mind = mind
	reset()


func reset() -> void:
	_saving = _mind.dice.chance(50)
	_looked = -LOOK
	_shot = 0
	_answer = ""


## Call once in every tick: decides whether a punish may spend the bar, and on
## an answer to each new shot.
func consider() -> void:
	if _mind.tick - _looked >= LOOK:
		_looked = _mind.tick
		var willing: bool = _mind.dice.chance(int(_mind.level.energy_percent))
		_mind.mine.bar = int(_mind.me.energy) if willing and not _holds_back() else -1
	var sight: Mind.Sight = _mind.sight
	if sight.shots == _shot:
		return
	_shot = sight.shots
	var level: Dictionary = _mind.level
	var dice: Mind.Dice = _mind.dice
	_answer = ""
	if dice.chance(level.deflect_percent):
		_answer = "deflect"
	elif dice.chance(level.sidestep_percent):
		_answer = "step"
		_side = InputWord.UP if dice.chance(50) else InputWord.DOWN
	elif dice.chance(int(level.energy_percent)):
		_answer = "jump"
	elif dice.chance(level.defend_percent):
		_answer = "guard"


## A word against the shot in the air, or -1 when there is nothing to do yet.
func answer_shot() -> int:
	var ticks: int = _arrives()
	if ticks < 0 or _answer == "":
		return -1
	match _answer:
		"guard":
			return InputWord.GUARD if ticks <= GUARD_LEAD else -1
		"step":
			if ticks > STEP_LEAD:
				return -1
			_answer = ""
			return _side
		"jump":
			if ticks > JUMP_LEAD or int(_mind.me.word) & InputWord.JUMP != 0:
				return -1
			_answer = ""
			return InputWord.JUMP
	if ticks > GUARD_LEAD:
		return -1
	# Toward is let go until then, so that it counts as a new press.
	if ticks > DEFLECT_LEAD or int(_mind.me.held) & Intent.TOWARD != 0:
		return 0
	_answer = "guard"
	return Relative.TOWARD | InputWord.GUARD


func _holds_back() -> bool:
	return _saving and int(_mind.me.energy) < int(_mind.rules.combat.energy_segment) \
			* int(_mind.rules.combat.energy_segments)


# Ticks until the shot seen should reach this fighter, carried on from where it
# was seen, or -1 when none is on the way.
func _arrives() -> int:
	var shot: Dictionary = _mind.sight.shot
	if shot.is_empty():
		return -1
	var speed: int = Fx.isqrt(int(shot.vx) * int(shot.vx) + int(shot.vz) * int(shot.vz))
	var since: int = _mind.tick - int(_mind.sight.shot_tick)
	var dx: int = int(_mind.me.x) - int(shot.x) - int(shot.vx) * since
	var dz: int = int(_mind.me.z) - int(shot.z) - int(shot.vz) * since
	if speed == 0 or dx * int(shot.vx) + dz * int(shot.vz) <= 0:
		return -1
	return maxi(Fx.isqrt(dx * dx + dz * dz) - int(_mind.rules.movement.body_radius), 0) / speed


## A move of Energy to begin from neutral, or {}.
func choose() -> Dictionary:
	if _mind.tick % LOOK != 0 or _mind.opponent_down() \
			or not _mind.dice.chance(int(_mind.level.energy_percent)):
		return {}
	var found: Array[Dictionary] = []
	for move: Dictionary in _mind.mine.energy:
		if int(move.cost) > int(_mind.me.energy) or (int(move.cost) > 0 and _holds_back()
				and int(move.ultimate) == 0):
			continue
		var fits: bool
		match String(move.kind):
			"projectile":
				fits = int(_mind.me.shot) == 0 and _mind.distance >= SHOT_FROM
			"beam":
				fits = _mind.distance >= BEAM_FROM and _mind.distance < _mind.mine.span(move)
			_:
				fits = _mind.distance <= _mind.mine.span(move) - 1000
		if fits:
			found.append(move)
	return {} if found.is_empty() else found[_mind.dice.below(found.size())]
