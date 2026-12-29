# How far a launched fighter has turned over backward, in whole degrees: 0 is
# upright, 90 flat on his back. For drawing only: no rule reads it. It is worked
# out here because an air hit has to keep in the state the turn it found him at
# (down_turn), so that nothing jumps and a rewind gives the same picture.
extends RefCounted

const Fx := preload("res://sim/fx.gd")

## What the last blow in the air does to the turn. reeled_by names the blow.
enum { LEVEL, RISING, DOWNWARD }
const UPWARD: Array[String] = ["Rising Moon", "Skyhook", "Drawn Breath", "Returning Cut",
		"Flying Knee", "Root and Branch"]
const OVERHEAD: Array[String] = ["Falling Leaf", "Heaven Splitter", "Straight Cut", "Air Drop",
		"Double Drop", "Mountain Fall", "Felled Tree", "Pole Drop", "Two-Foot Stamp", "Air Smash",
		"Five Finger Mountain"]

const LAUNCHED_AT: int = 8
## Flat on the back with the shoulders a little low: how a flight comes down.
const LANDS: int = 96
## Driven down he goes head over heels this far, and comes back to touch down on
## his upper back and not his head.
const DROPPED: int = 140
const DOWN_LANDS: int = 112
## A level blow twists him about his own length this far, then a little more.
const TWIST: int = 70
const CREEP: int = 10
## Never more upright than this after a hit in the air.
const LEAST: int = 75
const FASTEST: int = 6
## The fewest ticks a twist is taken out over, short of the floor.
const UNTWIST: int = 14
## [thousandths of the flight, degrees], from the launch. Fastest at the top.
const TRACK: Array = [[0, 8], [100, 16], [270, 32], [360, 46], [560, 94], [680, 106],
		[840, 116], [1000, 96]]


static func kind(by: String) -> int:
	return RISING if by in UPWARD else (DOWNWARD if by in OVERHEAD else LEVEL)


## The turn of a launched fighter, this many ticks before the state given.
static func at(fighter: Dictionary, ago: int = 0) -> int:
	var f: Dictionary = _flight(fighter, ago)
	if int(fighter.air_hits) == 0:
		return _tracked(clampi((f.falls - f.rise) * 500 / maxi(f.falls, 1), 0, 1000))
	var since: int = f.since
	var whole: int = f.whole
	var from: int = fighter.down_turn
	var wanted: int = from
	match kind(fighter.reeled_by):
		# His shoulders are lifted: back a little as he jackknifes, then on over.
		RISING:
			var lifted: int = maxi(from - 30, LEAST)
			wanted = from + (lifted - from) * mini(since, 8) / 8 if since <= 8 \
					else lifted + (LANDS - lifted) * (since - 8) / maxi(whole - 8, 1)
		# Held while he folds round the blow, then down to land.
		LEVEL:
			var held: int = maxi(from, LEAST)
			wanted = held if since <= 12 \
					else held + (LANDS - held) * (since - 12) / maxi(whole - 12, 1)
		DOWNWARD:
			wanted = mini(mini(DROPPED, maxi(from, LEAST) + 4 * since),
					DOWN_LANDS + 2 * (whole - since))
	return clampi(wanted, from - FASTEST * since, from + FASTEST * since)


## How far a blow in the air has twisted him about his own length, in whole
## degrees. A level one twists him out and a little on, and from the top of the
## flight he comes back, to land on his back.
static func twist(fighter: Dictionary, ago: int = 0) -> int:
	var hits: int = fighter.air_hits
	if hits == 0:
		return 0
	var f: Dictionary = _flight(fighter, ago)
	var since: int = f.since
	var left: int = f.whole - since
	var from: int = fighter.down_twist
	var wanted: int = from - signi(from) * mini(3 * since, absi(from))
	if kind(fighter.reeled_by) == LEVEL:
		var side: int = 1 if hits % 2 == 1 else -1
		# The tick of the top: past it what is left of the rise is below 0, and
		# that has to round down, where a division of integers rounds to 0.
		var top: int = since + (f.rise - posmod(f.rise, f.pull)) / f.pull
		# Sooner, where the way down from the top is too short to untwist evenly.
		var back: int = maxi(mini(top, f.whole - 4 - UNTWIST), 14)
		var held: int = side * (TWIST + clampi(mini(since, back) - 12, 0, CREEP))
		var span: int = maxi(f.whole - 4 - back, UNTWIST)
		wanted = held if since <= back else held * maxi(back + span - since, 0) / span
	wanted = clampi(wanted, -FASTEST * left, FASTEST * left)
	return clampi(wanted, from - FASTEST * since, from + FASTEST * since)


# The flight from the last blow as it was so many ticks ago: the ticks since the
# blow and from it to the floor, and what he rose and would fall at.
static func _flight(fighter: Dictionary, ago: int) -> Dictionary:
	var pull: int = maxi(int(fighter.gravity), 1)
	var back: int = mini(ago, int(fighter.action_tick))
	var rise: int = int(fighter.rise) + pull * back
	var height: int = maxi(int(fighter.y) - int(fighter.rise) * back - ((pull * back * back) >> 1), 0)
	var falls: int = Fx.isqrt(rise * rise + 2 * pull * height)
	var since: int = int(fighter.action_tick) - back
	return {"since": since, "whole": maxi(since + (rise + falls) / pull, 1), "rise": rise,
			"falls": falls, "pull": pull}


static func _tracked(done: int) -> int:
	var next: int = 1
	while next < TRACK.size() - 1 and int(TRACK[next][0]) < done:
		next += 1
	var from: Array = TRACK[next - 1]
	var to: Array = TRACK[next]
	return int(from[1]) + (int(to[1]) - int(from[1])) * (done - int(from[0])) \
			/ (int(to[0]) - int(from[0]))
