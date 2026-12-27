# A long scripted match whose hash every system must reproduce. It changes only
# when the movement rules or their data change on purpose.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const StateHash := preload("res://session/state_hash.gd")

const EXPECTED: int = 2212275481
const TICKS: int = 6000
## Opening as [player 1, player 2, ticks]: into each other, back to the edge, round
## it in opposite senses, then guard, duck and jumps.
const SCRIPT: Array = [
	[Kit.R, Kit.L, 60], [Kit.L, Kit.L, 180], [Kit.U, Kit.D, 240], [Kit.L | Kit.U, Kit.R | Kit.U, 200],
	[Kit.G, Kit.G | Kit.D, 30], [Kit.G | Kit.U | Kit.R, Kit.G, 10], [Kit.G, Kit.G | Kit.U | Kit.L, 40],
	[Kit.R | Kit.D, Kit.L | Kit.D, 120],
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
		var words: Array = script[tick] if tick < script.size() else [k.random_word(0), k.random_word(1)]
		k.hold(words[0], words[1])
		if tick % 10 == 9:
			trail.append(StateHash.of(k.state))
	var result: int = StateHash.of(trail)
	print("Match fingerprint: %d (%d events)" % [result, k.events.size()])
	t.equal(result, EXPECTED, "scripted match fingerprint")
