# Judges one step from what happens in the match: successes, misses and why.
# It only reads. A success counts only if no button the step does not use was
# pressed shortly before, so that pressing everything passes nothing.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Actions := preload("res://sim/actions.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Stage := preload("res://modes/lessons/stage.gd")

const BUTTONS: int = InputWord.HORIZONTAL | InputWord.VERTICAL | InputWord.KICK \
		| InputWord.ENERGY | InputWord.THROW | InputWord.ULTIMATE | InputWord.GUARD | InputWord.JUMP
## Ticks a button the step does not use spoils what follows.
const SPOILED: int = 60
## A miss this soon after another is the same attempt, still being pressed.
const AGAIN: int = 90
## Ticks after the player's last attack in which its miss is told apart.
const SETTLE: int = 3

var step: Dictionary
var done: int = 0
## The attack that came out, when it was not the one asked for.
var came: String = ""
var _missed_at: int = -1000
var _rules: Dictionary
var _allowed: int = 0
var _dirty: int = 0
var _word: int = 0
var _tick: int = 0
## The moves that have hit in the combo now running.
var _combo: Array[String] = []
## Whether this run of the combo or of the act has been counted or judged.
var _counted: bool = false
var _held_ticks: int = 0
var _blocked_at: int = -1000
var _pressed_at: Dictionary = {}
## The dummy's attack as it is avoided: within reach, and not yet touching.
var _threat: String = ""
var _moved_aside: bool = false


func _init(of_step: Dictionary, rules: Dictionary) -> void:
	step = of_step
	_rules = rules
	for pair: Array in step.show:
		_allowed |= Stage.word(pair[0]) & BUTTONS


func finished() -> bool:
	return done >= int(step.times)


## A new start of the same step: what was under way is forgotten, not the count.
func restart() -> void:
	_combo.clear()
	_counted = false
	_held_ticks = 0
	_blocked_at = -1000
	_threat = ""
	_pressed_at.clear()
	_missed_at = -1000


## The player's turn after being shown: presses made meanwhile spoil nothing.
func clean() -> void:
	_dirty = 0
	_word = 0


## Once a tick, with the player's word and the state after it. Returns
## "success", why it failed ("far", "wrong", "early", "late", "height",
## "guarded", "running", "running_both"), or "" for nothing to say.
func observe(events: Array, state: Dictionary, word: int) -> String:
	_tick += 1
	var pressed: int = word & ~_word
	_word = word
	for bit: int in InputWord.BUTTONS + [InputWord.GUARD, InputWord.JUMP]:
		if pressed & bit != 0:
			_pressed_at[bit] = _tick
	_dirty = SPOILED if pressed & BUTTONS & ~_allowed != 0 else maxi(_dirty - 1, 0)
	var result: String = _judge(events, state)
	# One attempt is one miss, however much of it goes wrong.
	if result != "" and result != "success":
		if _tick - _missed_at < AGAIN:
			return ""
		_missed_at = _tick
	if result == "success":
		if _dirty > 0 or finished():
			return ""
		done += 1
		# What the same attack or combo still does is no miss.
		_missed_at = _tick
	return result


func _judge(events: Array, state: Dictionary) -> String:
	var goal: Dictionary = step.goal
	match String(goal.type):
		"hit":
			return _hit(events, state, goal)
		"combo":
			return _combo_goal(events, state, goal)
		"act":
			return _act(state, goal)
		"avoid":
			return _avoid(events, state)
		"block":
			return _block(events, state, goal)
		"punish":
			return _punish(events, state)
		"escape":
			return _escape(events)
	return _deflect(events)


func _hit(events: Array, state: Dictionary, goal: Dictionary) -> String:
	for event: Dictionary in events:
		if event.kind == "hit" and event.who == 0:
			return "success" if event.move == goal.move else _other(event.move, goal.move)
		if event.kind == "block" and event.who == 0:
			return "guarded" if event.move == goal.move else _other(event.move, goal.move)
		if event.kind == "swing" and event.who == 0 and event.move != goal.move:
			return _other(event.move, goal.move)
	return _whiff(state)


# Another attack than the one asked for came out: a running one says why.
func _other(move: String, wanted: String) -> String:
	var moves: Dictionary = _rules.fighters[0].moves
	# A throw is no move of the list.
	came = move if moves.has(move) else "a throw"
	if not moves.has(move) or not String(moves[move].input).begins_with("run "):
		return "wrong"
	return "running_both" if moves.has(wanted) and String(moves[wanted].input).contains(" ") \
			else "running"


# An attack of the player's that has just run out without touching anything.
func _whiff(state: Dictionary) -> String:
	var me: Dictionary = state.fighters[0]
	if me.attack == "" or int(me.hit) != 0:
		return ""
	var move: Dictionary = Attacks.move_of(me, _rules)
	if int(me.attack_tick) != int(move.start) + int(move.live) - 1 + SETTLE:
		return ""
	var other: Dictionary = state.fighters[1]
	var apart := Vector2(int(other.x) - int(me.x), int(other.z) - int(me.z))
	return "far" if apart.length() > float(int(move.reach) + int(_rules.movement.body_radius)) else "late"


func _combo_goal(events: Array, state: Dictionary, goal: Dictionary) -> String:
	var result: String = ""
	var victim: Dictionary = state.fighters[1]
	for event: Dictionary in events:
		# The wrong opener is named as soon as it is swung, hit or not.
		# One swung just as a combo ran out is a late follow-up, told below.
		if event.kind == "swing" and event.who == 0 and int(victim.combo_hits) == 0 \
				and _combo.is_empty() and event.move != goal.moves[0]:
			_combo.clear()
			return _other(event.move, goal.moves[0])
		if event.kind == "hit" and event.who == 0:
			if int(victim.combo_hits) <= 1:
				_combo.clear()
				_counted = false
			_combo.append(event.move)
			var moves: Array = goal.moves
			var wanted: int = goal.get("hits", moves.size())
			# Once judged, right or wrong, nothing later in the same combo counts.
			if _counted:
				continue
			if _combo.size() <= moves.size() and _combo[-1] != moves[_combo.size() - 1]:
				_counted = true
				result = _other(event.move, moves[_combo.size() - 1])
			elif _combo.size() == wanted:
				_counted = true
				result = "success"
		elif event.kind == "block" and event.who == 0:
			_counted = true
			result = "guarded"
	if result != "":
		return result
	# The combo is over, short of what was asked: the next press came too late.
	if not _combo.is_empty() and int(victim.combo_hits) == 0:
		_combo.clear()
		var short: bool = not _counted
		_counted = false
		return "late" if short else ""
	return _whiff(state) if _combo.is_empty() else ""


func _act(state: Dictionary, goal: Dictionary) -> String:
	var me: Dictionary = state.fighters[0]
	var meets: bool = me.action == goal.action
	if meets and goal.has("way"):
		var move: int = me.move
		var side: bool = move & (4 | 8) != 0 and move & (1 | 2) == 0
		meets = side if goal.way == "side" else move == 1
	if meets and goal.has("held"):
		meets = _word & Stage.word(goal.held) != 0
	# A single step is one that was let go: it must end standing, not running.
	if goal.action == Actions.STEP:
		if meets:
			_counted = true
		elif _counted:
			_counted = false
			return "success" if me.action == Actions.IDLE else "late"
		return ""
	if not meets:
		_held_ticks = 0
		_counted = false
		return ""
	_held_ticks += 1
	if _held_ticks >= int(goal.get("ticks", 1)) and not _counted:
		_counted = true
		return "success"
	return ""


func _avoid(events: Array, state: Dictionary) -> String:
	var me: Dictionary = state.fighters[0]
	var them: Dictionary = state.fighters[1]
	for event: Dictionary in events:
		if event.who == 1 and event.kind in ["hit", "block"]:
			_threat = ""
			return "wrong" if _word & InputWord.GUARD != 0 else "late"
	if them.attack != "" and _threat == "":
		var move: Dictionary = Attacks.move_of(them, _rules)
		var apart := Vector2(int(them.x) - int(me.x), int(them.z) - int(me.z))
		if int(them.attack_tick) < int(move.start) \
				and apart.length() <= float(int(move.reach) + int(_rules.movement.body_radius)):
			_threat = them.attack
			_moved_aside = false
	if _threat == "":
		return ""
	if me.action in [Actions.DASH, Actions.STEP, Actions.RUN] and int(me.move) & (4 | 8) != 0:
		_moved_aside = true
	if them.attack == "":
		_threat = ""
		return "success" if _moved_aside else ""
	return ""


func _block(events: Array, state: Dictionary, goal: Dictionary) -> String:
	for event: Dictionary in events:
		if event.who != 1:
			continue
		if event.kind == "block" and event.move == goal.move:
			return "success"
		if event.kind == "hit":
			if _word & InputWord.GUARD != 0:
				return "height"
			return "early" if _tick - int(_pressed_at.get(InputWord.GUARD, -1000)) < 60 else "late"
	return ""


func _punish(events: Array, state: Dictionary) -> String:
	for event: Dictionary in events:
		if event.kind == "block" and event.who == 1:
			_blocked_at = _tick
		elif event.kind == "hit" and event.who == 1:
			_blocked_at = -1000
			return "height" if _word & InputWord.GUARD != 0 else "late"
		elif event.kind == "hit" and event.who == 0:
			var after: bool = _tick - _blocked_at <= 60
			_blocked_at = -1000
			return "success" if after else "wrong"
		elif event.kind == "block" and event.who == 0:
			_blocked_at = -1000
			return "late"
	return ""


func _escape(events: Array) -> String:
	for event: Dictionary in events:
		# Two throws that meet also break, with a strength of 1: not this.
		if event.kind == "escape" and event.who == 0 and int(event.strength) == 0:
			return "success"
		# A strike instead of the throw is named. A throw of the player's own, met
		# or not, was pressed before being grabbed.
		if event.who == 0 and event.kind in ["swing", "hit", "escape"]:
			if not (_rules.fighters[0].moves as Dictionary).has(event.get("move", "")):
				return "early"
			if event.kind == "swing":
				return _other(event.move, "Throw")
		if event.kind == "hit" and event.who == 1:
			return "early" if _tick - int(_pressed_at.get(InputWord.THROW, -1000)) < 60 else "late"
	return ""


func _deflect(events: Array) -> String:
	for event: Dictionary in events:
		if event.kind == "deflected" and event.who == 0:
			return "success"
		if event.kind == "deflect_failed" and event.who == 0:
			return "early"
		if event.kind in ["hit", "block"] and event.who == 1:
			return "late"
	return ""
