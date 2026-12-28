# A long scripted match whose hash every system must reproduce. It changes only
# when the rules or their data change on purpose.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const StateHash := preload("res://session/state_hash.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const K: int = InputWord.KICK
const EXPECTED: int = 3778012074
const TICKS: int = 6000
## Opening as [player 1, player 2, ticks]: into each other, back to the edge, round
## it in opposite senses, then guard, duck and jumps. Then walk in and attack:
## a blocked string, a clash, a launch into a string, a knockdown and a jump in.
const SCRIPT: Array = [
	[Kit.R, Kit.L, 60], [Kit.L, Kit.L, 180], [Kit.U, Kit.D, 240], [Kit.L | Kit.U, Kit.R | Kit.U, 200],
	[Kit.G, Kit.G | Kit.D, 30], [Kit.G | Kit.U | Kit.R, Kit.G, 10], [Kit.G, Kit.G | Kit.U | Kit.L, 40],
	[Kit.R | Kit.D, Kit.L | Kit.D, 120],
	[Kit.R, Kit.L, 90], [H, Kit.G, 1], [0, Kit.G, 6], [H, Kit.G, 1], [0, Kit.G, 80],
	[H, H, 1], [0, 0, 60], [Kit.R, Kit.L, 40], [Kit.L | V, 0, 1], [0, 0, 45], [H, 0, 1], [0, 0, 6],
	[H, 0, 1], [0, 0, 8], [V, 0, 1], [0, 0, 120], [Kit.R, Kit.L, 40], [Kit.D | V, 0, 1], [0, 0, 90],
	[Kit.G | Kit.U | Kit.R, 0, 1], [0, 0, 4], [V, Kit.G, 1], [0, Kit.G, 90], [0, Kit.U, 1],
	[0, 0, 90],
]


func run(t: Check) -> void:
	var k := Kit.new()
	k.seed_with(1227)
	var script: Array = []
	for part: Array in SCRIPT:
		for i: int in int(part[2]):
			script.append([part[0], part[1]])
	var trail: Array[int] = []
	for tick: int in TICKS:
		var words: Array = script[tick] if tick < script.size() else [k.fight_word(0), k.fight_word(1)]
		k.hold(words[0], words[1])
		if tick % 10 == 9:
			trail.append(StateHash.of(k.state))
	var result: int = StateHash.of(trail)
	print("Match fingerprint: %d (%d events)" % [result, k.events.size()])
	t.equal(result, EXPECTED, "scripted match fingerprint")
