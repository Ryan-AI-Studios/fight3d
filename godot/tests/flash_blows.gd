# Counts flashing around each strong blow on its own, as flash_match.gd does
# over a busy match: every knockdown, launcher and heavy blow of both fighters,
# near and at the edge of its reach, struck by either player, and met in the
# other's start-up as a counter; the long versions with the button held; and by
# their buttons, the blow from the perch and the one that knocks off it.
# Not a suite. It needs a window:
#   --resolution 768x432 ... -- normal  (or reduced)
# A second word is the moves to run, with commas, or "all"; a third word
# "shots" saves pictures at contact and 3, 6 and 12 ticks later into the folder
# of the fourth, in place of counting; the word "counter" at the end meets
# each in a start-up, and counts or pictures only that.
extends SceneTree

const FlashCount := preload("res://tests/flash_count.gd")
const Match := preload("res://sim/match.gd")
const Attacks := preload("res://sim/attacks.gd")
const InputWord := preload("res://sim/input_word.gd")

## The share of the picture this project limits.
const AREA: float = 0.025
const NAMES: Array[String] = ["itsuki", "shihou"]
## Meters apart: the near case, and where the search for the edge starts.
const NEAR: float = 1.2
const FAR: float = 6.0
const SHOT_AFTER: Array[int] = [0, 3, 6, 12]
## Ticks the scene stands before the blow begins.
const IDLE: int = 30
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

var _scene: Node
var _mode: String = ""
var _folder: String = ""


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
	for attacker: String in NAMES:
		for seat: int in (1 if _folder != "" else 2):
			await _seated(attacker, seat, wanted)
	quit()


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
		if not _strong(move, rules) and not long:
			continue
		var edge: float = _edge(name, seat)
		if edge < 0.0:
			print("MISSED %s never lands" % name)
			continue
		var kept: Array = [[0, 0]]
		if long:
			kept = [[InputWord.BUTTONS[int(move.button)], HELD]]
		if _folder != "":
			var countered: bool = "counter" in OS.get_cmdline_user_args()
			await _count(attacker, name, name + (" counter" if countered else ""), "near", seat,
					minf(edge, 1.8), countered, [[0, 0]], [])
			continue
		var all: bool = not "counter" in OS.get_cmdline_user_args()
		for own: Array in ([[[0, 0]], kept] if long and _strong(move, rules) else [kept]):
			var label: String = name + (" long" if long and own == kept else "")
			if all:
				await _count(attacker, name, label, "near", seat, NEAR, false, own, [])
				await _count(attacker, name, label, "edge", seat, edge, false, own, [])
			if seat == 0:
				await _count(attacker, name, label, "counter", seat, NEAR, true, own, [])
	for script: Dictionary in SCRIPTED:
		if "counter" in OS.get_cmdline_user_args() or script.who != attacker or (not wanted.is_empty() and not str(script.name) in wanted):
			continue
		for i: int in (1 if _folder != "" else 2):
			await _count(attacker, "", str(script.name), "near" if i == 0 else "far", seat,
					float(script.gaps[i]), false, script.own, script.other)
	_scene.queue_free()
	await process_frame


static func _scripted(name: String) -> bool:
	return SCRIPTED.any(func(script: Dictionary) -> bool: return script.name == name)


# The word pressed on a tick, mirrored for the player on the right.
static func _word(presses: Array, tick: int, mirrored: bool) -> int:
	var passed: int = 0
	for press: Array in presses:
		passed += int(press[1])
		if tick < passed:
			var word: int = press[0]
			if mirrored and word & (InputWord.LEFT | InputWord.RIGHT) != 0:
				word ^= InputWord.LEFT | InputWord.RIGHT
			return word
	return 0


static func _strong(move: Dictionary, rules: Dictionary) -> bool:
	if move.kind in ["beam", "projectile"] or int(move.get("scene", 0)) > 0:
		return false
	return int(move.damage) >= int(rules.combat.heavy_damage) \
			or str(move.on_hit) in ["launch", "knockdown"]


func _open(one: String, two: String) -> void:
	_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	_scene.fighters.assign([one, two])
	root.add_child(_scene)
	_scene.session.rules.combat.endless = 1
	_scene.set_physics_process(false)
	while _scene.effects.warming:
		await process_frame
	_scene.set_process(false)
	_scene.hud.visible = false
	_scene.effects.effects.set_reduced_flash(_mode == "reduced")


func _fresh() -> Dictionary:
	var state: Dictionary = Match.new_state(_scene.session.rules)
	state.phase = "fight"
	return state


# The state with the two this far apart.
func _placed(gap: float) -> Dictionary:
	var state: Dictionary = _fresh()
	var half: int = roundi(gap * 5000.0)
	state.fighters[0].x = -half
	state.fighters[1].x = half
	return state


func _lands(events: Array, by: int) -> bool:
	return events.any(func(event: Dictionary) -> bool:
			return event.kind in ["hit", "counter", "launch"] and int(event.who) == by)


# The farthest the move still lands from, by the rules alone, or -1.
func _edge(name: String, by: int) -> float:
	var rules: Dictionary = _scene.session.rules
	var gap: float = FAR
	while gap >= 0.8:
		var state: Dictionary = _placed(gap)
		Attacks.begin(state.fighters[by], state.fighters[1 - by], name, true)
		for i: int in 90:
			if _lands(Match.advance(state, rules, [0, 0]), by):
				return gap
		gap -= 0.1
	return -1.0


# The other's move to be caught in and the tick to begin it, by the rules alone,
# so that the forced move lands as a Counter Hit: the slow cut where that does,
# else another slow move, as some attacks pass by the cut's wind-up. Empty if
# none does.
func _catch(name: String, by: int, gap: float, own: Array, slow: String) -> Array:
	var rules: Dictionary = _scene.session.rules
	var names: Array = [slow]
	var theirs: Dictionary = rules.fighters[_fresh().fighters[1 - by].who].moves
	names.append_array(theirs.keys().filter(func(other: String) -> bool:
			return not theirs[other].kind in ["beam", "projectile"] and int(theirs[other].start) >= 18))
	for other: String in names:
		for begins: int in range(0, 50, 2):
			var state: Dictionary = _placed(gap)
			Attacks.begin(state.fighters[by], state.fighters[1 - by], name, true)
			for i: int in 90:
				if i == begins:
					Attacks.begin(state.fighters[1 - by], state.fighters[by], other, true)
				var words: Array = [0, 0]
				words[by] = _word(own, i, by == 1)
				var events: Array = Match.advance(state, rules, words)
				if events.any(func(event: Dictionary) -> bool: return event.kind in ["hit", "counter", "launch"]):
					if i > begins and events.any(func(event: Dictionary) -> bool:
							return event.kind == "counter" and int(event.who) == by):
						return [other, begins]
					break
	return []


# move_name is the move to force, or empty for one the presses bring by themselves.
func _count(attacker: String, move_name: String, name: String, where: String, by: int,
		gap: float, countered: bool, own: Array, other: Array) -> void:
	var shown := FlashCount.new(AREA)
	var plain := FlashCount.new(AREA)
	var effects: Node3D = _scene.effects.effects
	_scene.effects.clear()
	# The count of ticks goes on, or the session would keep the new events back.
	var ticked: int = _scene.session.state.tick
	_scene.session.state = _placed(gap)
	_scene.session.state.tick = ticked
	_scene._older = _scene.session.state.duplicate(true)
	for i: int in IDLE:
		await _tick()
	var state: Dictionary = _scene.session.state
	_about_to_strike(state)
	var total: int = 90
	# The move the other is caught in and the tick he starts it, or never.
	var caught: Array = ["", -1]
	if move_name != "":
		var forced: Dictionary = _scene.session.rules.fighters[state.fighters[by].who].moves[move_name]
		total = int(forced.total) + (HELD if forced.has("long") else 0)
		if countered:
			var slow: String = SLOW[NAMES[1 - NAMES.find(attacker)]]
			caught = _catch(move_name, by, gap, own, slow)
			if caught.is_empty():
				print("MISSED %s cannot be met as a Counter Hit" % name)
				return
		Attacks.begin(state.fighters[by], state.fighters[1 - by], move_name, true)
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
		await _tick(words)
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
				root.get_texture().get_image().save_png(_folder.path_join("%s_%02d.png"
						% [name.replace(" ", "_"), i - contact]))
			continue
		await RenderingServer.frame_post_draw
		shown.add(FlashCount.luminances(root.get_texture().get_image()))
		effects.visible = false
		_scene.effects.effects.screen.visible = false
		await process_frame
		await RenderingServer.frame_post_draw
		plain.add(FlashCount.luminances(root.get_texture().get_image()))
		effects.visible = true
		_scene.effects.effects.screen.visible = true
	if countered and (not "counter" in kinds or struck.find("own") >= 0):
		print("MISSED %s was not the Counter Hit: %s %s" % [name, kinds, struck])
	if _folder == "":
		print("BLOW|%s|%s|%s|p%d|%.1f|%.1f|%.1f|%.1f|%s|%s|%s|%s" % [_mode, name, where, by + 1, gap,
				shown.flashes_in_a_second(), plain.flashes_in_a_second(), shown.widest * 100.0,
				",".join(kinds), _after(shown.changes, contact), _after(plain.changes, contact),
				",".join(struck)])


# The ticks of the changes, counted from the contact.
static func _after(changes: PackedInt32Array, contact: int) -> PackedInt32Array:
	var after := PackedInt32Array()
	for tick: int in changes:
		after.append(tick - contact)
	return after


## The scene has stood and the blow is next: for what has to be set from there.
func _about_to_strike(_state: Dictionary) -> void:
	pass


func _tick(words: Array = [0, 0]) -> void:
	_scene.step(words)
	_scene.view.draw_between(_scene._older, _scene.session.state, 1.0)
	_scene.effects.frame(1.0 / 60.0, false, _scene.session.state, _scene.session.rules)
	await process_frame
