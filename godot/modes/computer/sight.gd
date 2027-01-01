# What the computer has seen of its opponent: only what is on screen, and only as
# it was some ticks ago. Nothing about what the opponent is pressing is kept.
extends RefCounted

const VISIBLE: Array[String] = ["x", "y", "z", "facing", "action", "action_tick", "attack",
	"attack_tick", "long", "health", "echo", "echo_x", "echo_z", "echo_move", "echo_tick", "echo_long",
	"who", "perch"]
const REMEMBERED: int = 6
const GUARDING: Array[String] = ["guard", "duck", "blockstun"]

var delay: int
## The opponent as last seen. {} before anything has been.
var seen: Dictionary = {}
## Counts the attacks seen, so that each is answered once.
var serial: int = 0
## Names of the attacks seen lately, newest last.
var recent: Array[String] = []
## The tick the seen attack began, as far as the computer can tell.
var began: int = 0
## The newest tick at which the opponent was seen to lose health.
var hurt_at: int = 0
## The tick since which it has been seen to guard or duck, or -1.
var guarding_from: int = -1
## The opponent's projectile as last seen, or {}, the tick it was seen on and how
## many have been seen.
var shot: Dictionary = {}
var shot_tick: int = 0
var shots: int = 0

var _waiting: Array[Dictionary] = []


func _init(reaction_ticks: int) -> void:
	delay = reaction_ticks


## Call once for each tick with the state as it is. Only the copy made delay
## ticks ago can be looked at afterwards.
func observe(state: Dictionary, opponent: int) -> void:
	var snapshot: Dictionary = {"tick": state.tick}
	for key: String in VISIBLE:
		snapshot[key] = state.fighters[opponent][key]
	snapshot.shot = {}
	for flying: Dictionary in state.projectiles:
		if int(flying.who) == opponent:
			snapshot.shot = {"x": flying.x, "z": flying.z, "vx": flying.vx, "vz": flying.vz}
	_waiting.append(snapshot)
	if seen.is_empty():
		_see(snapshot)
	while not _waiting.is_empty() and int(_waiting[0].tick) <= int(state.tick) - delay:
		_see(_waiting.pop_front())


func _see(next: Dictionary) -> void:
	if next.attack != "" and (seen.is_empty() or seen.attack != next.attack
			or int(next.attack_tick) < int(seen.attack_tick)):
		serial += 1
		recent.append(next.attack)
		if recent.size() > REMEMBERED:
			recent.pop_front()
	if next.attack != "":
		began = int(next.tick) - int(next.attack_tick)
	if not seen.is_empty() and int(next.health) < int(seen.health):
		hurt_at = next.tick
	if not (next.shot as Dictionary).is_empty() and shot.is_empty():
		shots += 1
	shot = next.shot
	shot_tick = next.tick
	if not GUARDING.has(next.action):
		guarding_from = -1
	elif guarding_from < 0:
		guarding_from = next.tick
	seen = next


## How often the newest attack came among the last few.
func repeats() -> int:
	return 0 if recent.is_empty() else recent.count(recent.back())
