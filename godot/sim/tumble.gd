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
const OVERHEAD: Array[String] = ["Falling Leaf", "Heaven Splitter", "Straight Cut",
		"Storm Lunge", "Air Drop", "Double Drop", "Mountain Fall", "Felled Tree", "Pole Drop",
		"Two-Foot Stamp", "Vaulting Kick", "Air Smash", "Five Finger Mountain", "Stone Rhythm"]

const LAUNCHED_AT: int = 8
## Flat on the back with the shoulders a little low: how a flight comes down.
const LANDS: int = 96
const DROPPED: int = 150
## Never more upright than this after a hit in the air.
const LEAST: int = 75
const FASTEST: int = 6
## [thousandths of the flight, degrees], from the launch. Fastest at the top.
const TRACK: Array = [[0, 8], [100, 16], [270, 32], [360, 46], [560, 94], [680, 106],
		[840, 116], [1000, 96]]


static func kind(by: String) -> int:
	return RISING if by in UPWARD else (DOWNWARD if by in OVERHEAD else LEVEL)


## The turn of a launched fighter, this many ticks before the state given.
static func at(fighter: Dictionary, ago: int = 0) -> int:
	var pull: int = maxi(int(fighter.gravity), 1)
	var back: int = mini(ago, int(fighter.action_tick))
	var rise: int = int(fighter.rise) + pull * back
	var height: int = maxi(int(fighter.y) - int(fighter.rise) * back - ((pull * back * back) >> 1), 0)
	var falls: int = Fx.isqrt(rise * rise + 2 * pull * height)
	if int(fighter.air_hits) == 0:
		return _tracked(clampi((falls - rise) * 500 / maxi(falls, 1), 0, 1000))
	var since: int = int(fighter.action_tick) - back
	var whole: int = maxi(since + (rise + falls) / pull, 1)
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
			wanted = mini(DROPPED, maxi(from, LEAST) + 4 * since)
	return clampi(wanted, from - FASTEST * since, from + FASTEST * since)


static func _tracked(done: int) -> int:
	var next: int = 1
	while next < TRACK.size() - 1 and int(TRACK[next][0]) < done:
		next += 1
	var from: Array = TRACK[next - 1]
	var to: Array = TRACK[next]
	return int(from[1]) + (int(to[1]) - int(from[1])) * (done - int(from[0])) \
			/ (int(to[0]) - int(from[0]))
