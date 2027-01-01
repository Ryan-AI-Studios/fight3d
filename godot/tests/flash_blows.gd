# Counts flashing around each strong blow on its own, as flash_match.gd does
# over a busy match: every knockdown, launcher and heavy blow of both fighters,
# near and at the edge of its reach, struck by either player, and met in the
# other's start-up as a counter; the long versions with the button held; by
# their buttons, the blow from the perch and the one that knocks off it; and
# each launcher followed by a second blow in the air, as early and as late as it
# can land (flash_follow.gd), asked for with the launcher's name.
# Not a suite. It needs a window:
#   --resolution 768x432 --fixed-fps 60 ... -- normal  (or reduced)
# A second word is the moves to run, with commas, or "all"; a third word
# "shots" saves pictures at contact and 3, 6 and 12 ticks later into the folder
# of the fourth, in place of counting; the word "counter" at the end meets
# each in a start-up, and counts or pictures only that.
extends "res://tests/flash_scene.gd"

const FlashCount := preload("res://tests/flash_count.gd")
const Follow := preload("res://tests/flash_follow.gd")

## The share of the picture this project limits.
const AREA: float = 0.025
## Flashes a second a case may show as drawn; more and the run fails.
const LIMITS: Dictionary = {"normal": 3.0, "reduced": 2.5}
const NAMES: Array[String] = ["itsuki", "shihou"]
## Meters apart in the near case.
const NEAR: float = 1.2
const SHOT_AFTER: Array[int] = [0, 3, 6, 12]
## And for a close strike.
const CLOSE_STRIKE: float = 0.8
## Ticks still counted after the move is over.
const AFTER: int = 45
## A slow cut to be countered in.
const SLOW: Dictionary = {"itsuki": "Heaven Splitter", "shihou": "Mountain Fall"}
## Ticks a button is held to draw a move out.
const HELD: int = 14
## Onto the staff: back and Kick, as the player on the left presses it.
const CLIMB: int = InputWord.LEFT | InputWord.KICK
## Blows only buttons can bring: who strikes, their presses and the other's as
## [word, ticks], and the meters apart, near and far.
const SCRIPTED: Array[Dictionary] = [
	{"name": "Felled Tree", "who": "shihou", "own": [[CLIMB, 1], [0, 29], [InputWord.VERTICAL, 1]],
			"other": [], "gaps": [1.8, 2.6]},
	{"name": "Knocked off", "who": "itsuki", "own": [[0, 20], [InputWord.DOWN | InputWord.HORIZONTAL, 1]],
			"other": [[CLIMB, 1]], "gaps": [1.2, 1.8]},
]

var _folder: String = ""
## A case was over its limit, or never landed.
var _failed: bool = false

func _initialize() -> void:
	_run.call_deferred(OS.get_cmdline_user_args())


func _run(args: PackedStringArray) -> void:
	_mode = args[0] if not args.is_empty() else ""
	if not _mode in ["normal", "reduced"]:
		printerr("Usage: ... -- normal or reduced, [moves or all], [shots folder]")
		quit(1)
		return
	var wanted: PackedStringArray = args[1].split(",") if args.size() > 1 and args[1] != "all" \
			else PackedStringArray()
	_folder = args[3] if args.size() > 3 and args[2] == "shots" else ""
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if not await FlashCount.steady(self):
		return
	for attacker: String in NAMES:
		for seat: int in (1 if _folder != "" else 2):
			await _seated(attacker, seat, wanted)
	quit(1 if _failed or unseen else 0)


# One scene for each of the two seats the striker may sit in.
func _seated(attacker: String, seat: int, wanted: PackedStringArray) -> void:
	var other: String = NAMES[1 - NAMES.find(attacker)]
	await _open(attacker if seat == 0 else other, other if seat == 0 else attacker)
	var rules: Dictionary = _scene.session.rules
	var moves: Dictionary = rules.fighters[_fresh().fighters[seat].who].moves
	for name: String in moves:
		var move: Dictionary = moves[name]
		if _scripted(name) or (not wanted.is_empty() and not name in wanted):
			continue
		var long: bool = move.has("long") and _strong(move.long, rules)
		# A move asked for by name is counted however hard it hits.
		if wanted.is_empty() and not _strong(move, rules) and not long:
			continue
		var kept: Array = [[InputWord.BUTTONS[int(move.button)], HELD]] if long else [[0, 0]]
		var all: bool = not "counter" in OS.get_cmdline_user_args()
		for own: Array in ([[[0, 0]], kept] if long and _strong(move, rules) else [kept]):
			var label: String = name + (" long" if long and own == kept else "")
			# Each version at its own edge: a held move may reach further.
			var edge: float = _edge(name, seat, own)
			if edge < 0.0:
				_miss("%s never lands" % label)
				continue
			if _folder != "":
				await _count(attacker, name, label + ("" if all else " counter"), "near", seat,
						minf(edge, 1.8), not all, own, [])
				continue
			if all:
				await _count(attacker, name, label, "near", seat, CLOSE_STRIKE if move.has("close") else NEAR, false, own, [])
				await _count(attacker, name, label, "edge", seat, edge, false, own, [])
			if seat == 0:
				await _count(attacker, name, label, "counter", seat, CLOSE_STRIKE if move.has("close") else NEAR, true, own, [])
	for script: Dictionary in SCRIPTED:
		if "counter" in OS.get_cmdline_user_args() or script.who != attacker or (not wanted.is_empty() and not str(script.name) in wanted):
			continue
		for i: int in (1 if _folder != "" else 2):
			await _count(attacker, "", str(script.name), "near" if i == 0 else "far", seat,
					float(script.gaps[i]), false, script.own, script.other)
	for case: Array in Follow.CASES:
		if _folder != "" or "counter" in OS.get_cmdline_user_args() or not moves.has(case[0]) \
				or (not wanted.is_empty() and not str(case[0]) in wanted):
			continue
		var ends: Array = Follow.find(_scene.session.rules, _placed(NEAR), seat, case[0], case[1])
		if ends.is_empty():
			_miss("%s never follows %s" % [case[1], case[0]])
			continue
		for end: Array in (ends if ends[0][2] != ends[1][2] else [ends[0]]):
			await _count(attacker, case[0], "%s then %s at %d" % [case[0], case[1], end[2]], "near", seat,
					NEAR, false, [], [], Follow.new(seat, case[1], end[0], end[1]))
	_scene.queue_free()
	await process_frame


static func _scripted(name: String) -> bool:
	return SCRIPTED.any(func(script: Dictionary) -> bool: return script.name == name)


static func _strong(move: Dictionary, rules: Dictionary) -> bool:
	if move.kind in ["beam", "projectile"] or int(move.get("scene", 0)) > 0:
		return false
	return int(move.damage) >= int(rules.combat.heavy_damage) \
			or str(move.on_hit) in ["launch", "knockdown"]


# move_name is the move to force, or empty for one the presses bring by themselves.
func _count(attacker: String, move_name: String, name: String, where: String, by: int,
		gap: float, countered: bool, own: Array, other: Array, follow: RefCounted = null) -> void:
	# Each case its own scene: effect seeds, the shake's clock, the tick and the
	# cloth would otherwise carry from one into the next and change its count.
	if _used:
		_scene.queue_free()
		await process_frame
		await _open(_pair[0], _pair[1])
	_used = true
	var shown := FlashCount.new(AREA)
	var plain := FlashCount.new(AREA)
	var effects: Node3D = _scene.effects.effects
	_scene.effects.clear()
	# The count of ticks goes on, or the session would keep the new events back.
	var ticked: int = _scene.session.state.tick
	_scene.session.state = _placed(gap)
	_scene.session.state.tick = ticked
	_scene._older = _scene.session.state.duplicate(true)
	for i: int in 30:
		await _tick()
	var state: Dictionary = _scene.session.state
	var total: int = 90
	# The move the other is caught in and the tick he starts it, or never.
	var caught: Array = ["", -1]
	if move_name != "":
		var forced: Dictionary = _scene.session.rules.fighters[state.fighters[by].who].moves[move_name]
		total = int(forced.total) + (HELD if forced.has("long") else 0)
		if countered:
			# The one who stands opposite, who in a mirror is the attacker himself.
			var slow: String = SLOW[_pair[1 - by]]
			caught = _catch(move_name, by, gap, own, slow)
			if caught.is_empty():
				_miss("%s cannot be met as a Counter Hit" % name)
				return
		Attacks.begin(state.fighters[by], state.fighters[1 - by], move_name, true)
	if follow != null:
		# The longest wait and the flight after it.
		total = Follow.WAITS + 60
	var followed: bool = false
	var contact: int = -1
	var kinds: Array = []
	var health: Array = state.fighters.map(func(fighter: Dictionary) -> int: return fighter.health)
	# Who lost health: a countered move may be met by the other's blow first.
	var struck: Array = []
	for i: int in total + AFTER:
		var words: Array = [0, 0]
		words[by] = _word(own, i, by == 1)
		words[1 - by] = _word(other, i, by == 0)
		if i == caught[1]:
			var now: Dictionary = _scene.session.state
			Attacks.begin(now.fighters[1 - by], now.fighters[by], caught[0], true)
		if follow != null:
			words[by] = follow.word(_scene.session.state, _scene.session.rules)
		await _tick(words)
		followed = followed or int(_scene.session.state.fighters[1 - by].air_hits) > 0
		for who: int in 2:
			var left: int = _scene.session.state.fighters[who].health
			if left < health[who]:
				struck.append("own" if who == by else "other")
			health[who] = left
		for kind: String in _scene.effects.last_kinds:
			if kind in ["hit", "counter", "launch"]:
				kinds.append(kind)
				contact = i if contact < 0 else contact
		if _folder != "":
			if contact >= 0 and (i - contact) in SHOT_AFTER:
				await RenderingServer.frame_post_draw
				picture(self, _scene.hud, _scene.session.state).save_png(_folder.path_join("%s_%02d.png"
						% [name.replace(" ", "_"), i - contact]))
			continue
		await RenderingServer.frame_post_draw
		shown.add(FlashCount.luminances(picture(self, _scene.hud, _scene.session.state)))
		effects.visible = false
		_scene.effects.effects.screen.visible = false
		await process_frame
		await RenderingServer.frame_post_draw
		plain.add(FlashCount.luminances(picture(self, _scene.hud, _scene.session.state)))
		effects.visible = true
		_scene.effects.effects.screen.visible = true
	if countered and (not "counter" in kinds or struck.find("own") >= 0):
		_miss("%s was not the Counter Hit: %s %s" % [name, kinds, struck])
	elif contact < 0:
		_miss("%s %s at %.1f m" % [name, where, gap])
	if follow != null and not followed:
		_miss("%s: nothing followed in the air" % name)
	if _folder == "":
		print("BLOW|%s|%s|%s|p%d|%.1f|%.1f|%.1f|%.1f|%s|%s|%s|%s|next %.2f" % [_mode, name, where, by + 1, gap,
				shown.flashes_in_a_second(), plain.flashes_in_a_second(), shown.widest * 100.0,
				",".join(kinds), _after(shown.changes, contact), _after(plain.changes, contact),
				",".join(struck), shown.nearest() * 100.0])
		if shown.flashes_in_a_second() > float(LIMITS[_mode]):
			_failed = true
			print("OVER %s %s p%d: %.1f flashes a second" % [name, where, by + 1,
					shown.flashes_in_a_second()])


# A case that does not happen has not been counted.
func _miss(what: String) -> void:
	_failed = true
	print("MISSED " + what)
