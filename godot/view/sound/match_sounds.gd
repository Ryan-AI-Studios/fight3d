# What a match sounds like. Reads the confirmed events and the states, never
# writes to either. Sounds wait for the drawn frame that shows their flash; after
# ticks caught up at once only the newest are played, one of each.
extends Node

const SoundPlayer := preload("res://view/sound/sound_player.gd")
const Reactions := preload("res://sim/reactions.gd")
const Rounds := preload("res://sim/rounds.gd")
const Units := preload("res://view/units.gd")
const EnergySounds := preload("res://view/sound/energy_sounds.gd")
const FinalSounds := preload("res://view/sound/final_sounds.gd")
const Bodies := preload("res://view/bodies.gd")
const EffectParts := preload("res://view/effect_parts.gd")
const SpringKeys := preload("res://view/model/spring_keys.gd")
const Weight := preload("res://view/sound/weight.gd")
const MonkeyStrike := preload("res://view/monkey/monkey_strike.gd")

## Ticks a sound may be late and still be worth playing.
const STALE: int = 3
## How long an event's id is remembered, well past anything replayed.
const REMEMBERED: int = 600
## As the effects have it: a falling body reaches the floor this long before the
## fall ends.
const FLOOR_EARLY: int = 5
## The match's own sounds, which come from no place in the arena.
const ROUNDS: Array[String] = ["round_opens", "round_won", "match_won"]
## Higher wins a voice. Hits are over swings.
const PRIORITY: Dictionary = {"dash": 0, "land": 0, "swing_light": 1, "swing_heavy": 1,
	"swing_kick": 1, "staff_swing_light": 1, "staff_swing_heavy": 1,
	"grab": 2, "deflect_missed": 2, "knockdown": 3, "escape": 3,
	"block": 4, "staff_block": 4, "hit_light": 5, "hit_kick": 5, "claw_hit": 5,
	"staff_hit_light": 5, "hit_heavy": 6, "staff_hit_heavy": 6, "counter": 6,
	"throw_land": 6, "thud_heavy": 6, "thud_launch": 6, "thud_slam": 6, "deflect": 7, "round_opens": 8, "round_won": 8, "match_won": 8,
	"staff_climb": 1, "staff_hop": 1, "false_step": 1, "staff_grow": 2, "staff_knocked": 3,
	"no_energy": 1, "drawn_breath": 2, "wind_release": 2, "wind_flight": 2, "wind_gone": 1,
	"energy_charge": 4, "energy_lock": 5, "beam_fire": 6, "beam_clash": 7, "wind_deflect": 7,
	"storm_open": 8, "storm_draw": 8, "storm_cuts": 8, "storm_sheathe": 8, "storm_click": 8,
	"storm_burst": 8, "mountain_open": 8, "mountain_grow": 8, "mountain_drop": 8,
	"mountain_land": 8, "mountain_yawn": 8, "last_line_breath": 8, "last_line_cut": 8,
	"last_line_tear": 8, "last_line_ink": 8, "last_line_sheathe": 8, "last_line_click": 8,
	"up_you_go_tap": 8, "up_you_go_launch": 8, "up_you_go_clouds": 8, "up_you_go_moon": 8,
	"up_you_go_yawn": 8, "up_you_go_knock": 8, "up_you_go_shrink": 8}
## The sound of each event that needs nothing but its kind. Deflect, the throws
## and the rounds are named differently by the rules than by the files.
const PLAIN: Dictionary = {"counter": "counter", "dash": "dash",
	"deflected": "deflect", "deflect_failed": "deflect_missed", "grab": "grab",
	"escape": "escape", "round_start": "round_opens", "no_energy": "no_energy",
	"beam": "beam_fire", "beam_clash": "beam_clash", "projectile": "wind_release",
	"projectile_gone": "wind_gone", "shot_deflected": "wind_deflect",
	"perch": "staff_climb", "hop_off": "staff_hop", "false_step": "false_step",
	"staff_grow": "staff_grow", "knocked_off": "staff_knocked",
	"stone_echo": "false_step", "echo": "staff_grow", "echo_gone": "staff_knocked"}
## The tick of a spring at which its legs are thrown over.
const KICKS: int = 10
## A throw's slam is a hit and a knockdown by this name, which is no move's.
const THROW: String = "Throw"
## Only the weightiest of these is played for one frame: two hits are not louder.
const HITS: Array[String] = ["hit_light", "staff_hit_light", "claw_hit", "hit_kick", "hit_heavy",
		"staff_hit_heavy"]

var player: SoundPlayer
## The names played by the last drawn frame, for tests.
var played: Array[String] = []
## [name, tick, place in the world] and for a lasting sound its fighter.
var _waiting: Array = []
## Per fighter: what will be heard when the falling body lands, or "".
var _falling: Array[String] = ["", ""]
var _sprung: Array = [0, 0]
## Ids of events already taken, as a replayed tick repeats them.
var _heard: Dictionary = {}
var _tick: int = 0
var landings := preload("res://view/crumple_landings.gd").new()
var weight := Weight.new()
var _energy := EnergySounds.new()
var _final := FinalSounds.new()


func _ready() -> void:
	player = SoundPlayer.new()
	add_child(player)
	for name: String in PRIORITY:
		player.variants(name) # read now, so that the first hit does not wait on the disk


## Once for each tick, with its confirmed events and the state after it.
func observe(events: Array, state: Dictionary, rules: Dictionary) -> void:
	if int(state.tick) < _tick:
		clear()
		_heard.clear()
	_tick = state.tick
	for name: String in _energy.stops(state, rules):
		player.stop(name)
		_waiting = _waiting.filter(func(entry: Array) -> bool: return entry[0] != name)
	for gone: Array in _energy.ended:
		player.stop(gone[0], gone[1])
		_waiting = _waiting.filter(func(entry: Array) -> bool:
				return entry.size() < 4 or entry[0] != gone[0] or entry[3] != gone[1])
	for name: String in _final.stops(state, rules):
		player.stop(name)
		_waiting = _waiting.filter(func(entry: Array) -> bool: return entry[0] != name)
	_waiting.append_array(_energy.cues)
	_waiting.append_array(_final.cues)
	_waiting = _waiting.filter(_fresh)
	for id: int in _heard.keys():
		if int(_heard[id]) < _tick - REMEMBERED:
			_heard.erase(id)
	var fresh: Array = events.filter(func(event: Dictionary) -> bool: return not _heard.has(event.id))
	weight.read(fresh, state, rules)
	# A match stepped by hand, out of the tree, has no player yet.
	if player != null:
		player.hush(weight.hush)
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		# A thrown body is drawn in flight to the end of the fall.
		var early: int = 1 if _falling[i] == "throw_land" else FLOOR_EARLY
		if _falling[i] != "" and (fighter.action != Reactions.FALL
				or int(fighter.action_tick) >= int(rules.combat.fall_ticks) - early):
			_waiting.append([_falling[i], _tick, Units.point(fighter.x, 0, fighter.z)])
			if _falling[i] == "throw_land":
				weight.slam(i, Units.point(fighter.x, 0, fighter.z))
			_falling[i] = ""
		# Springing up: cloth at the kick, both feet at the landing.
		var up: int = EffectParts.spring_tick(_sprung, i, fighter)
		var lands: int = SpringKeys.lands(Bodies.staffed(rules.fighters[fighter.who].name))
		if up == KICKS or up == lands:
			_waiting.append(["swing_kick" if up == KICKS else "land", _tick,
					Units.point(fighter.x, 0, fighter.z)])
		var part: String = landings.part(i, state)
		if part != "":
			_waiting.append(["knockdown" if part == "hip" else "land", _tick,
					Units.point(fighter.x, 0, fighter.z)])
	for event: Dictionary in events:
		if _heard.has(event.id):
			continue
		_heard[event.id] = _tick
		if event.kind == "knockdown":
			# Heard when the body lands, not when the blow meets it. A throw's
			# slam, told just before, is already waiting.
			var fallen: int = 1 - int(event.who)
			# One a scene laid down does not fall now.
			if landings.crumpled(fallen, state):
				continue
			if _falling[fallen] == "" and state.fighters[fallen].action != "lie":
				_falling[fallen] = "knockdown"
			continue
		var name: String = name_of(event, state, rules)
		if name == "throw_land":
			_falling[1 - int(event.who)] = name
		elif (name.contains("swing") or name == "drawn_breath") and state.phase in [Rounds.CLOSING, Rounds.OVER]:
			continue # the round is decided: what is still swung makes no sound
		elif name != "":
			_waiting.append([name, int(event.tick), Units.point(event.x, event.y, event.z)])
	for blow: Dictionary in weight.blows:
		if Weight.THUD.has(blow.tier) and blow.id is int:
			_waiting.append([Weight.THUD[blow.tier], int(blow.get("tick", _tick)), blow.at])


## The sound an event asks for, or "".
static func name_of(event: Dictionary, state: Dictionary, rules: Dictionary) -> String:
	var kind: String = event.kind
	if PLAIN.has(kind):
		return PLAIN[kind]
	if kind == "land":
		# A launched body hits the floor, a jump only touches it.
		return "knockdown" if state.fighters[event.who].action == "lie" else "land"
	if kind == "round_end":
		var wins: Array = state.wins
		var over: bool = maxi(wins[0], wins[1]) >= int(rules.combat.rounds_to_win) \
				and wins[0] != wins[1]
		return "match_won" if over else "round_won"
	if kind == "block":
		return _blocked(event, state, rules)
	if kind != "swing" and kind != "hit":
		return ""
	if event.move == THROW:
		return "throw_land"
	var fighter: Dictionary = rules.fighters[state.fighters[event.who].who]
	var move: Dictionary = fighter.moves[event.move]
	var heavy: bool = int(move.damage) >= int(rules.combat.heavy_damage)
	# Drawn Breath has its own; the wind and the beam are heard as they leave.
	if kind == "swing" and int(move.get("energy", 0)) != 0 and not move.kind in ["projectile", "beam"]:
		return "drawn_breath"
	var weight: String = "_heavy" if heavy else "_light"
	var by: String = _struck_by(fighter.name, move)
	if by == "staff":
		return "staff_" + kind + weight
	if by == "claw" and kind == "hit":
		return "claw_hit"
	# The pommel knocks: wood on the body, not an edge.
	if by == "knock":
		return "swing_kick" if kind == "swing" else "staff_hit" + weight
	if by == "claw" or by == "kick":
		return "swing_kick" if kind == "swing" else "hit_kick"
	return kind + weight


# The part that strikes: "blade", "staff", "claw" or "kick" (a foot, both feet or
# the whole body). Of one with a staff the drawing says, not the move's kind.
static func _struck_by(name: String, move: Dictionary) -> String:
	# An elbow and a knee are body blows.
	if move.has("close"):
		return {"pommel": "knock", "butt": "staff"}.get(move.close, "kick")
	if not Bodies.staffed(name):
		return "kick" if move.kind == "kick" else "blade"
	# What the staff sends out lands as wood and stone too.
	if move.kind in ["projectile", "beam"]:
		return "staff"
	var by: String = MonkeyStrike.by(move)
	return by if by in ["staff", "claw"] else "kick"


# A block is wood where a staff takes the blow or gives it, whoever holds it.
# The event's who is the one who struck.
static func _blocked(event: Dictionary, state: Dictionary, rules: Dictionary) -> String:
	if Bodies.staffed(rules.fighters[state.fighters[1 - int(event.who)].who].name):
		return "staff_block"
	var attacker: Dictionary = rules.fighters[state.fighters[event.who].who]
	var move: Dictionary = attacker.moves.get(event.move, {})
	# Only the staff itself: not a claw, a foot or what it sends out.
	if Bodies.staffed(attacker.name) and not move.is_empty() \
			and not move.kind in ["projectile", "beam"] and _struck_by(attacker.name, move) == "staff":
		return "staff_block"
	return "block"


## Once for each drawn frame. waiting is true while the match stands still for a
## menu or a lost controller. camera places each sound left or right.
func frame(waiting: bool, camera: Camera3D) -> void:
	if waiting:
		player.stop_all()
		_waiting.clear()
		played.clear()
		return
	var due: Dictionary = {}
	for entry: Array in _waiting.filter(_fresh):
		due[[entry[0], entry[3] if entry.size() > 3 else -1]] = entry[2]
	_waiting.clear()
	var hit: String = ""
	for name: String in HITS:
		if due.has([name, -1]):
			if hit != "":
				due.erase([hit, -1])
			hit = name
	var thud: String = ""
	for name: String in Weight.THUDS:
		if due.has([name, -1]):
			if thud != "":
				due.erase([name, -1])
			else:
				thud = name
	if thud != "":
		player.duck(Weight.DUCK[thud])
	played.clear()
	var keys: Array = due.keys()
	keys.sort_custom(func(a: Array, b: Array) -> bool: return PRIORITY[a[0]] > PRIORITY[b[0]])
	for key: Array in keys:
		var name: String = key[0]
		played.append(name)
		var at := Vector2.ZERO
		if camera != null:
			at = camera.get_viewport().get_visible_rect().size * 0.5 if ROUNDS.has(name) \
					else camera.unproject_position(due[key])
		# The swing that lands with a thud is the blow's own, and stays full.
		var own: bool = thud != "" and (name.contains("swing") or name == "drawn_breath")
		player.play(name, PRIORITY[name], at, key[1], own)


## A restart or rematch: nothing of the last fight is heard.
func clear() -> void:
	_waiting.clear()
	_falling = ["", ""]
	_sprung = [0, 0]
	_energy.clear()
	_final.clear()
	weight.clear()
	_heard.clear()
	_tick = 0
	played.clear()
	player.stop_all()


func _fresh(entry: Array) -> bool:
	return _tick - int(entry[1]) <= STALE
