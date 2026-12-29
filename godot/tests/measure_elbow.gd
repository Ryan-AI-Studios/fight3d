# Where Itsuki's elbows are on every tick of every move, state, exchange and held
# scene, at tenths of a tick. Needs the private art:
# godot --headless --path godot --script res://tests/measure_elbow.gd
# [-- moves states plays scenes] for only some of it.
# Not part of verify.
extends SceneTree

const Strike := preload("res://tests/strike_kit.gd")
const Models := preload("res://tests/measure_model.gd")
const MatchView := preload("res://view/match_view.gd")
const Wrist := preload("res://view/model/wrist.gd")
const SwordElbow := preload("res://view/model/sword_elbow.gd")
const Attacks := preload("res://sim/attacks.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Units := preload("res://view/units.gd")

const TENTHS: int = 10
const SCENES: Array = [["Ultimate", InputWord.ULTIMATE, 1.8, false],
		["Final Stroke", InputWord.HORIZONTAL, 1.4, true]]

var _strike := Strike.new()
var _view: MatchView
var _range := SwordElbow.new()
## Per name: [out of range deg, above cm, before cm, inside cm, wrist live,
## wrist else, jump cm], each the worst, and where the first of those happened.
var _rows: Dictionary = {}
var _last: Array = [null, null]
var _hands: Array = [Vector3.ZERO, Vector3.ZERO]
var _last_name: String = ""
## The nearest any arm's line comes to straight back, in degrees: the carried
## frame's one bad direction.
var _back: float = 180.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_view = MatchView.new()
	root.add_child(_view)
	_view.build(_strike.k.rules)
	if _view.model(0) == null:
		print("SKIPPED: the private art is not here, so nothing was measured or checked")
		quit()
		return
	var model: Node = _view.model(0)
	_range.measure(model.rig)
	var parts: PackedStringArray = OS.get_cmdline_user_args()
	if parts.is_empty():
		parts = ["moves", "states", "plays", "scenes"]
	if parts.has("moves"):
		_moves()
	if parts.has("states"):
		_states()
		_about()
	if parts.has("plays"):
		_plays()
	_view.queue_free()
	for scene: Array in SCENES if parts.has("scenes") else []:
		await _scene(scene)
	_report()
	quit()


func _moves() -> void:
	var all: Dictionary = _strike.k.rules.fighters[0].moves
	for name: String in all:
		if int(all[name].get("scene", 0)) > 0:
			continue
		if _strike.moves.has(name):
			_strike.begin(name, 16000)
		else:
			_strike.k.reset()
			_strike.apart(16000)
			_strike.k.state.fighters[0].energy = 300
			Attacks.begin(_strike.k.fighter(0), _strike.k.fighter(1), name, true)
		var move: Dictionary = all[name]
		_settle(_strike.k.state)
		for tick: int in int(move.total):
			var older: Dictionary = _strike.k.state.duplicate(true)
			_strike.k.hold(0, 0)
			var on: int = int(_strike.k.fighter(0).attack_tick)
			_ticks(_view, older, _strike.k.state, name, tick,
					on >= int(move.start) and on < int(move.start) + int(move.live))


func _states() -> void:
	for state: Array in Models.STATES:
		_strike.k.reset()
		_settle(_strike.k.state)
		var older: Dictionary = {}
		for tick: int in int(state[1]):
			var newer: Dictionary = _strike.k.state.duplicate(true)
			newer.fighters[0].action = state[0]
			newer.tick += tick
			newer.fighters[0].action_tick = tick + 1
			_ticks(_view, newer if older.is_empty() else older, newer, state[0], tick, false)
			older = newer


func _plays() -> void:
	for play: Array in Models.PLAYS:
		var kit: RefCounted = _strike.k
		kit.reset()
		_strike.apart(int(play[1]))
		if int(play[2]) > 0:
			kit.state.fighters[1].health = play[2]
		_settle(kit.state)
		for tick: int in Models.PLAY_TICKS:
			var older: Dictionary = kit.state.duplicate(true)
			var words: Array = play[3].get(tick, [0, 0])
			kit.hold(words[0], words[1])
			_ticks(_view, older, kit.state, play[0], tick, false)


# Standing and walking, at tenths, and again at one draw a tick as a game at sixty
# draws them.
func _about() -> void:
	for about: Array in [["stance", 0], ["walk", InputWord.RIGHT], ["walk back", InputWord.LEFT]]:
		for whole: bool in [false, true]:
			var kit: RefCounted = _strike.k
			kit.reset()
			_strike.apart(30000)
			_settle(kit.state)
			var name: String = about[0] + (" whole" if whole else "")
			for tick: int in 60:
				var older: Dictionary = kit.state.duplicate(true)
				kit.hold(about[1], 0)
				if whole:
					_view.draw_between(older, kit.state, 1.0)
					_sample(_view.model(0), name, tick, false)
				else:
					_ticks(_view, older, kit.state, name, tick, false)


# Forgets the pose before, so that one row's end does not run into the next.
func _settle(state: Dictionary) -> void:
	_view.model(0).reset()
	_view.draw_between(state, state, 1.0)
	_last = [null, null]


# A held scene, played through the game as a player sees it.
func _scene(scene: Array) -> void:
	var game: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	root.add_child(game)
	game.session.state.phase = "fight"
	game.session.rules.combat.endless = 1
	game.set_physics_process(false)
	while game.effects.warming:
		await process_frame
	game.set_process(false)
	game.session.state.fighters[0].x = int(Units.METER * float(scene[2]) * -0.5)
	game.session.state.fighters[1].x = int(Units.METER * float(scene[2]) * 0.5)
	if scene[3]:
		game.session.rules.combat.endless = 0
		game.session.state.wins[0] = int(game.session.rules.combat.rounds_to_win) - 1
		game.session.state.fighters[1].health = 1
	game.session.state.fighters[0].energy = 300
	var older: Dictionary = game.session.state.duplicate(true)
	var full: int = 0
	for tick: int in range(-30, 700):
		var pressed: int = scene[1] if tick == 1 else 0
		if scene[3] and tick in [90, 91]:
			pressed = InputWord.DOWN
		elif scene[3] and tick in [93, 94, 95]:
			pressed = InputWord.RIGHT | InputWord.ENERGY
		game.step([pressed, 0])
		var state: Dictionary = game.session.state
		var left: int = int(state.get("scene_left", 0))
		full = maxi(full, left)
		if full > 0 and left == 0:
			break
		if full > 0:
			_ticks(game.view, older, state, scene[0], full - left, false)
		else:
			game.view.draw_between(older, state, 1.0)
		older = state.duplicate(true)
	game.queue_free()
	await process_frame


func _ticks(view: MatchView, older: Dictionary, newer: Dictionary, name: String, tick: int,
		live: bool) -> void:
	for tenth: int in TENTHS:
		view.draw_between(older, newer, float(tenth + 1) / TENTHS)
		_sample(view.model(0), name, tick, live)


func _sample(model: Node, name: String, tick: int, live: bool) -> void:
	var rig: RefCounted = model.retarget.rig
	var chest: Basis = rig.turned("UpperChest")
	var trunk: Array = _range.posed(rig)
	var row: Array = _rows.get_or_add(name, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, {}, 0.0, 0, 0.0, 0.0])
	# Sub-ticks with the second hand off the hilt.
	row[9] += 1 if model.retarget.off_hand.free else 0
	for i: int in 2:
		var side: String = "Left" if i == 0 else "Right"
		var shoulder: Vector3 = rig.at(side + "UpperArm")
		var elbow: Vector3 = rig.at(side + "LowerArm")
		var hand: Vector3 = rig.at(side + "Hand")
		# With the hand low an elbow is neither lifted nor put before the arm.
		var held: float = smoothstep(0.08, -0.08, (hand - shoulder).dot(chest.y))
		var angle: float = SwordElbow.angle(shoulder, elbow, hand, chest, -1.0 if i == 0 else 1.0)
		var may: Vector3 = SwordElbow.limits(shoulder, hand, chest, -1.0 if i == 0 else 1.0)
		var over: float = 0.0 if is_nan(angle) else maxf(maxf(angle - may.z, may.x - angle), 0.0)
		var found: Array = [over,
				maxf((elbow - shoulder).dot(chest.y), 0.0) * held * 100.0,
				_before(shoulder, elbow, hand, chest) * held * 100.0, 0.0]
		found[3] = _range.inside(trunk, elbow, hand) * 100.0
		var head: float = _range.headed(shoulder, elbow, hand, 0.75) * 100.0
		row[11] = maxf(row[11], _range.in_head(hand) * 100.0)
		if head > float(row[10]) + 0.001:
			row[10] = head
			(row[7] as Dictionary)[10] = "%s t%d" % [side.to_lower(), tick]
		_back = minf(_back, rad_to_deg((chest.inverse() * (hand - shoulder)).angle_to(Vector3.LEFT)))
		for k: int in 4:
			if found[k] > float(row[k]) + 0.001:
				row[k] = found[k]
				(row[7] as Dictionary)[k] = "%s t%d" % [side.to_lower(), tick]
		# Where the elbow is by the chest, so that the body's own travel is left out.
		var now: Vector3 = chest.inverse() * (elbow - rig.at("UpperChest"))
		var reached: Vector3 = chest.inverse() * (hand - rig.at("UpperChest"))
		if tick > 0 and _last[i] != null and _last_name == name:
			var went: float = now.distance_to(_last[i]) * 100.0
			if went > float(row[6]):
				row[6] = went
				(row[7] as Dictionary)[6] = "%s jump t%d" % [side.to_lower(), tick]
			# An elbow may go as fast as its hand does, and no faster past 8 cm.
			var excess: float = went - maxf(reached.distance_to(_hands[i]) * 100.0, 8.0)
			if excess > float(row[8]):
				row[8] = excess
				(row[7] as Dictionary)[8] = "%s elbow t%d" % [side.to_lower(), tick]
		_last[i] = now
		_hands[i] = reached
	_last_name = name
	var bend: float = Wrist.bend(rig)
	var at: int = 4 if live else 5
	# The first tick of a row is still settling from being set down.
	if tick > 0 and bend > float(row[at]):
		row[at] = bend
		(row[7] as Dictionary)[at] = "wrist t%d" % tick


# How far in meters the elbow stands before the line from shoulder to hand, seen
# from the side.
func _before(shoulder: Vector3, elbow: Vector3, hand: Vector3, chest: Basis) -> float:
	var line: Vector3 = (hand - shoulder).normalized()
	var off: Vector3 = elbow - shoulder - line * (elbow - shoulder).dot(line)
	var flat: Vector3 = chest.inverse() * line
	return maxf(off.dot((chest * Vector3(-flat.y, flat.x, 0.0)).normalized()), 0.0)


func _report() -> void:
	print("worst over all ticks: degrees past the elbow's range, cm the elbow is above the shoulder,"
			+ " cm before the line from shoulder to hand, cm inside the trunk; wrist degrees; cm in a tenth of a tick;"
			+ " cm inside the head, the arm and the hand apart")
	print("nearest an arm comes to straight back: %.0f degrees" % _back)
	print("%-24s %6s %6s %6s %6s %6s %6s %6s %6s %6s %6s  %s" % ["", "range", "above", "before", "inside",
			"wr.live", "wrist", "jump", "over", "loose", "head", "hand  where"])
	var names: Array = _rows.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return _score(a) > _score(b))
	for name: String in names:
		var row: Array = _rows[name]
		print("%-24s %6.0f %6.1f %6.1f %6.1f %6.0f %6.0f %6.1f %6.1f %6d %5.1f %5.1f  %s" % [name, row[0], row[1],
				row[2], row[3], row[4], row[5], row[6], row[8], row[9], row[10], row[11], _where(row[7])])


func _where(found: Dictionary) -> String:
	var said: Array = []
	for column: int in 11:
		if found.has(column):
			said.append("%s: %s" % [["range", "above", "before", "inside", "live", "wrist", "jump", "", "over", "", "head"][column],
					found[column]])
	return ", ".join(said)


# A hand's breadth of clipping or of lifting weighs as much as fifty degrees.
func _score(name: String) -> float:
	var row: Array = _rows[name]
	return float(row[0]) + (float(row[1]) + float(row[3]) + float(row[10])) * 5.0 + float(row[2]) * 2.0
