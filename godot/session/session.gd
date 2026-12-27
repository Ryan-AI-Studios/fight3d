# Input history, prediction, correction and replay around the simulation.
# Input number i takes the state from tick i to tick i + 1.
extends RefCounted

const Match := preload("res://sim/match.gd")

const HISTORY: int = 8
## Stands for an input that has not arrived yet.
const UNKNOWN: int = -1

var rules: Dictionary
var state: Dictionary
var start: Dictionary
## Ticks for which both inputs are known; their events can no longer change.
var confirmed_tick: int = 0
## Both words of every confirmed tick, for the replay file.
var confirmed_inputs: Array = []

# The last ticks, oldest first: {"state": before, "words", "real", "events"}.
var _frames: Array = []
var _confirmed_events: Array = []
# The words of the newest frame already dropped, which predictions continue.
var _dropped_words: Array = [0, 0]


func _init(match_rules: Dictionary, start_state: Dictionary = {}) -> void:
	rules = match_rules
	start = Match.new_state(rules) if start_state.is_empty() else start_state.duplicate(true)
	state = start.duplicate(true)
	confirmed_tick = state.tick


## False while going on would drop a tick that still awaits an input.
func can_advance() -> bool:
	return _frames.size() < HISTORY or int(_frames[0].state.tick) < confirmed_tick


## Runs one tick. Pass UNKNOWN for a missing input. Returns its predicted
## events, or nothing without advancing when can_advance is false.
func advance(words: Array) -> Array:
	if not can_advance():
		return []
	if _frames.size() == HISTORY:
		_dropped_words = _frames.pop_front().words
	var frame: Dictionary = {"words": [0, 0], "real": [false, false], "events": []}
	for player: int in 2:
		if int(words[player]) != UNKNOWN:
			frame.words[player] = words[player]
			frame.real[player] = true
	_frames.append(frame)
	_run(_frames.size() - 1)
	_confirm()
	return frame.events


## Gives the real input of a tick that was predicted. If the guess was wrong,
## rewinds and replays. Returns the number of ticks replayed, or -1 if that
## input is already known or its tick is not kept any more.
func correct(tick: int, player: int, word: int) -> int:
	var index: int = -1
	for i: int in _frames.size():
		if int(_frames[i].state.tick) == tick:
			index = i
	if index < 0 or _frames[index].real[player]:
		return -1
	var frame: Dictionary = _frames[index]
	var wrong: bool = frame.words[player] != word
	frame.words[player] = word
	frame.real[player] = true
	var replayed: int = 0
	if wrong:
		state = (frame.state as Dictionary).duplicate(true)
		for i: int in range(index, _frames.size()):
			_run(i)
			replayed += 1
	_confirm()
	return replayed


## Events of newly confirmed ticks, each handed out once.
func take_confirmed() -> Array:
	var events: Array = _confirmed_events
	_confirmed_events = []
	return events


# Predicts the missing words, remembers the state and steps it.
func _run(index: int) -> void:
	var frame: Dictionary = _frames[index]
	var previous: Array = _dropped_words if index == 0 else _frames[index - 1].words
	for player: int in 2:
		if not frame.real[player]:
			frame.words[player] = previous[player]
	frame.state = state.duplicate(true)
	frame.events = Match.advance(state, rules, frame.words)


func _confirm() -> void:
	for frame: Dictionary in _frames:
		if int(frame.state.tick) != confirmed_tick:
			continue
		if not (frame.real[0] and frame.real[1]):
			return
		confirmed_tick += 1
		confirmed_inputs.append((frame.words as Array).duplicate())
		_confirmed_events.append_array(frame.events)
