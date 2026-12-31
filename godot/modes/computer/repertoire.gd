# What a fighter can do, read from the move data. No move is ever named here.
extends RefCounted

const Dice := preload("res://modes/computer/dice.gd")
const Choices := preload("res://modes/computer/choices.gd")
const Close := preload("res://sim/close.gd")

var moves: Dictionary
var opening: Array[Dictionary] = []
## The close strikes, by the letter of the button.
var close: Dictionary = {}
var _close_range: int
var air: Array[Dictionary] = []
## Those made on top of Perch.
var perched: Array[Dictionary] = []
## The moves of Energy and the Ultimate, and what a punish may spend on them.
var energy: Array[Dictionary] = []
var bar: int = -1
var _radius: int
var _used: Array[String] = []


func _init(rules: Dictionary, who: int) -> void:
	moves = rules.fighters[who].moves
	_radius = rules.movement.body_radius
	_close_range = rules.combat.close_range
	for letter: String in ["H", "V", "K"]:
		if Close.named(rules, who, letter) != "":
			close[letter] = moves[Close.named(rules, who, letter)]
	for name: String in rules.fighters[who].by_input.values():
		var move: Dictionary = moves[name]
		if move.energy != 0 or move.ultimate != 0:
			energy.append(move)
			continue
		if move.direction == "perch":
			perched.append(move)
		else:
			(air if move.direction == "air" else opening).append(move)


## How far apart two centers may be for the move to touch.
func span(move: Dictionary) -> int:
	return int(move.travel) + int(move.reach) + _radius


## What the buttons give from this far away: close in, a close strike in the
## place of the plain blow on its button. It takes the other to be on their feet.
func from(distance: int) -> Array[Dictionary]:
	if distance >= _close_range:
		return opening
	var result: Array[Dictionary] = []
	for move: Dictionary in opening:
		var letter: String = move.input
		result.append(close.get(letter, move))
	return result


func longest() -> int:
	var result: int = 0
	for move: Dictionary in opening:
		result = maxi(result, span(move))
	return result


func remember(name: String) -> void:
	_used.append(name)
	if _used.size() > 6:
		_used.pop_front()


## A move to attack with, or {}. guard is what the opponent was seen doing:
## "stand", "duck", "perch" or "", or "break" to go under a standing guard. careful favours moves that are safe when blocked.
func choose(dice: Dice, distance: int, guard: String, careful: bool,
		running: bool) -> Dictionary:
	var weights: Array = []
	var usable: Array[Dictionary] = from(distance)
	for move: Dictionary in usable:
		var weight: int = 12
		# Quick cuts up close, long ones from further out.
		if distance < 17000:
			weight += maxi(24 - int(move.start), 0)
		elif span(move) >= distance:
			weight += 10
		if int(move.start) > 22:
			weight = weight * 2 / 3
		weight = weight * Choices.wanted(guard, move) / 100
		if careful and int(move.block_stun) - (int(move.live) - 1 + int(move.rest)) >= -10:
			weight *= 2
		if move.direction == "run":
			weight = weight if running or distance > 25000 else 0
		weight = weight * 4 / (1 + 3 * _used.count(move.name))
		if not _used.is_empty() and _used.back() == move.name:
			weight /= 4
		weights.append(weight)
	var at: int = dice.weighted(weights)
	return {} if at < 0 else usable[at]


## The hardest hit that lands within ticks from this far away, or {}.
func answer(dice: Dice, distance: int, ticks: int, running: bool) -> Dictionary:
	var best: Dictionary = {}
	var score: int = -1
	var usable: Array[Dictionary] = from(distance) + energy.filter(func(move: Dictionary) -> bool:
			return int(move.cost) > 0 and int(move.cost) <= bar)
	for move: Dictionary in usable:
		if int(move.start) > ticks or span(move) < distance + 500 \
				or (move.direction == "run" and not running):
			continue
		var next: int = int(move.damage) + dice.below(30) - 30 * _used.count(move.name) \
				+ (30 if not move.follow.is_empty() else 0)
		if best.is_empty() or next > score:
			best = move
			score = next
	return best
