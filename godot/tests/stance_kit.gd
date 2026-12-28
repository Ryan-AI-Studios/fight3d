# Shihou against a dummy that is made to start any move. Not a suite.
extends RefCounted

const Kit := preload("res://tests/sim_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const Perch := preload("res://sim/perch.gd")
const InputWord := preload("res://sim/input_word.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const K: int = InputWord.KICK
const E: int = InputWord.ENERGY

var k: Kit
## Shihou's place: 0 or 1.
var who: int = 0


func _init(opponent: String = "itsuki", place: int = 0) -> void:
	who = place
	var names: Array[String] = [opponent, opponent]
	names[place] = "shihou"
	k = Kit.new(names)


func me() -> Dictionary:
	return k.fighter(who)


func foe() -> Dictionary:
	return k.fighter(1 - who)


func moves() -> Dictionary:
	return k.rules.fighters[who].moves


## Holds Shihou's word, in "toward" terms, and the dummy's, for some ticks.
func hold(word: int, other: int = 0, ticks: int = 1) -> void:
	var words: Array[int] = [0, 0]
	words[who] = word
	words[1 - who] = other
	k.hold(words[0], words[1], ticks)


## The screen direction toward the dummy and away from it.
func toward() -> int:
	return Kit.R if int(me().side) > 0 else Kit.L


func away() -> int:
	return Kit.L if int(me().side) > 0 else Kit.R


## A fresh match with the two this far apart, Shihou on his own side.
func apart(distance: int) -> void:
	k.reset()
	var side: int = 1 if who == 0 else -1
	k.place(who, -side * (distance >> 1), 0)
	k.place(1 - who, side * (distance - (distance >> 1)), 0)


## Climbs, and waits until a move from up there may be chosen.
func climb() -> void:
	hold(away() | K)
	hold(0, 0, int(k.rules.fighters[who].perch.enter_ticks) - 1)


## The dummy starts this move now, whatever it was doing.
func attack(name: String) -> void:
	foe().energy = 30000
	Attacks.begin(foe(), me(), name, true)


## Ticks until an attack of anyone and its freeze are over, or at most these.
func run_out(ticks: int = 90) -> void:
	hold(0, 0, ticks)
