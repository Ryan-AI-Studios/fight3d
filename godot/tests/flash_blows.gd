# Counts flashing around each strong blow on its own, as flash_match.gd does
# over a busy match: every knockdown, launcher and heavy blow of both fighters,
# near and at the edge of its reach, struck by either player, and met in the
# other's start-up as a counter. Not a suite. It needs a window:
#   --resolution 768x432 ... -- normal  (or reduced)
# A second word is the moves to run, with commas, or "all"; a third word
# "shots" saves pictures at contact and 3, 6 and 12 ticks later into the folder
# of the fourth, in place of counting.
extends SceneTree

const FlashCount := preload("res://tests/flash_count.gd")
const Match := preload("res://sim/match.gd")
const Attacks := preload("res://sim/attacks.gd")

## The share of the picture this project limits.
const AREA: float = 0.025
const NAMES: Array[String] = ["itsuki", "shihou"]
## Meters apart: the near case, and where the search for the edge starts.
const NEAR: float = 1.2
const FAR: float = 6.0
const SHOT_AFTER: Array[int] = [0, 3, 6, 12]
## Ticks still counted after the move is over.
const AFTER: int = 45
## A slow cut to be countered in.
const SLOW: Dictionary = {"itsuki": "Heaven Splitter", "shihou": "Mountain Fall"}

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
		if not _strong(moves[name], rules) or (not wanted.is_empty() and not name in wanted):
			continue
		var edge: float = _edge(name, seat)
		if edge < 0.0:
			print("MISSED %s never lands" % name)
		elif _folder != "":
			await _count(attacker, name, "near", seat, minf(edge, 1.8), false)
		else:
			await _count(attacker, name, "near", seat, NEAR, false)
			await _count(attacker, name, "edge", seat, edge, false)
			if seat == 0:
				await _count(attacker, name, "counter", seat, NEAR, true)
	_scene.queue_free()
	await process_frame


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


func _count(attacker: String, name: String, where: String, by: int, gap: float,
		countered: bool) -> void:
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
	var move: Dictionary = _scene.session.rules.fighters[state.fighters[by].who].moves[name]
	if countered:
		Attacks.begin(state.fighters[1 - by], state.fighters[by],
				SLOW[NAMES[1 - NAMES.find(attacker)]], true)
	Attacks.begin(state.fighters[by], state.fighters[1 - by], name, true)
	var contact: int = -1
	var kinds: Array = []
	var health: Array = state.fighters.map(func(fighter: Dictionary) -> int: return fighter.health)
	# Who lost health: a countered move may be met by the other's blow first.
	var struck: Array = []
	for i: int in int(move.total) + AFTER:
		await _tick()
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


func _tick() -> void:
	_scene.step([0, 0])
	_scene.view.draw_between(_scene._older, _scene.session.state, 1.0)
	_scene.effects.frame(1.0 / 60.0, false, _scene.session.state, _scene.session.rules)
	await process_frame
