# Writes view/model/arm_turns.gd: the staff fighter's arms on every tick of the
# strikes named, arrived where they are going when the blow lands. Run it again
# after a change to a strike's pose or to how his arms are solved, then freeze
# (node tools/balance.mjs freeze). Needs the private art:
# godot --headless --path godot --script res://tests/make_arm_turns.gd [-- --moves=A,B]
extends SceneTree

const Strike := preload("res://tests/strike_kit.gd")
const Units := preload("res://view/units.gd")
const MatchView := preload("res://view/match_view.gd")
const ArmRepair := preload("res://tests/arm_repair.gd")
const ArmSmooth := preload("res://tests/arm_smooth.gd")
const ArmPlan := preload("res://view/monkey/arm_plan.gd")
const ArmTurns := preload("res://view/model/arm_turns.gd")
const StrikeRoll := preload("res://view/model/strike_roll.gd")
const MonkeyStrike := preload("res://view/monkey/monkey_strike.gd")
const ArmDraws := preload("res://tests/arm_draws.gd")
const Moves := preload("res://view/monkey/monkey_moves.gd")
const TickClock := preload("res://tests/tick_clock.gd")

## The index, and beside it a folder with a file for each strike.
const INTO: String = "res://view/model/arm_turns.gd"
const FOLDER: String = "res://view/model/arm_turns/"
## Poses it takes the arms to arrive from anywhere.
const ARRIVING: int = 5
## The most an elbow's way turns from one tick's row to the next, in radians: the
## solver's choices can flip, the arm may not. A hand's turn is left as solved.
const WAY_TICK: float = PI / 6.0
## The most a hand turns from one tick's row to the next before the blow.
const HAND_TICK: float = PI / 4.0
## Hands that turn too far in one tick as played: [hand, ticks from the blow],
## set midway between the ticks either side.
const SPREAD: Dictionary = {"Stone Rhythm": [[1, -10]], "Double Drop": [[1, -12]],
		"Air Smash": [[0, -13], [0, -12], [0, -11], [0, -12]], "Tail Feint": [[0, -22]], "Toe Crusher": [[0, -13]]}
## Elbows that snap a tick as played: [arm, ticks from the blow], set midway or as given.
const WAYS: Dictionary = {"Toe Crusher": ArmSmooth.FORWARD, "Air Swing": [[0, -2], [1, 8]],
		"Grass Sweep": [[1, -3]], "Lazy Swing": [[1, -11], [1, -1], [1, 5]],
		"Mountain Fall": ArmSmooth.OVER_TOP, "Tail Feint": ArmSmooth.OUT_TO_SIDE,
		"Monkey Leap": ArmSmooth.LEAP_FORWARD, "Felled Tree": ArmSmooth.FELLED_ROUND,
		"Root and Branch": ArmSmooth.ROOT_ROUND,
		"Air Smash": ArmSmooth.SMASH_ROUND, "Double Drop": ArmSmooth.DROP_UP}
## A hand turned and placed along the staff this little has not moved.
const STILL_TURN: float = 0.05
const STILL_PLACE: float = 0.005

static var _moves: Dictionary

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var strike := Strike.new(["shihou", "itsuki"])
	var view := MatchView.new()
	root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	var model: Node3D = view.model(0)
	if model == null:
		print("SKIPPED: the private art is not here, so no arms were planned")
		quit()
		return
	var names: PackedStringArray = _strikes(strike.k.rules.fighters[0].moves)
	for word: String in OS.get_cmdline_user_args():
		if word.begins_with("--moves="):
			names = word.trim_prefix("--moves=").split(",", false)
	var listed: PackedStringArray = PackedStringArray(ArmTurns.TURNS.keys())
	model.retarget.arm_plan.finding = true
	_moves = strike.k.rules.fighters[0].moves
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for name: String in names:
		var move: Dictionary = strike.k.rules.fighters[0].moves[name]
		var rows: Array = _rows(strike, view, name)
		if rows.is_empty():
			printerr("the arms were not written: %s never reaches its blow" % name)
			quit(1)
			return
		_write(name, ArmPlan.key(name, move, model.retarget._height), rows, move)
		if not listed.has(name):
			listed.append(name)
		print(name)
	_index(listed)
	quit()


# Every strike made with the staff: the legs and the throws of energy are not his arms'.
static func _strikes(moves: Dictionary) -> PackedStringArray:
	var found: PackedStringArray = []
	for name: String in moves:
		var move: Dictionary = moves[name]
		if move.kind in ["horizontal", "vertical"] and not move.has("cast") \
				and int(move.get("scene", 0)) == 0 and MonkeyStrike.by(move) == "staff":
			found.append(name)
	return found


static func _ticks(strike: RefCounted, name: String) -> Array:
	return ArmDraws.of(strike, name)


# Plays the draws from the guard and returns the row of each tick's first one,
# and for the last tick wanted the row the game holds: the hold's last draw.
static func _play(view: Node, draws: Array, ticks: int) -> Array:
	var rows: Array = []
	view.model(0).reset()
	view.draw_between(draws[0][0], draws[0][0], 1.0)
	for draw: Array in draws:
		if draw[3] and rows.size() == ticks:
			break
		var row: Array = _draw(view, draw, false)
		if draw[3]:
			rows.append(row)
		elif rows.size() == ticks and int(draw[1].freeze) > 0:
			rows[-1] = row
	return rows


static func _rows(strike: RefCounted, view: Node, name: String) -> Array:
	var draws: Array = _ticks(strike, name)
	var ticks: Array = draws.filter(func(draw: Array) -> bool: return draw[3])
	# The blow arrives on the tick before the first live one.
	var blow: int = -1
	for i: int in ticks.size():
		if ticks[i][2] < int(strike.k.rules.fighters[0].moves[name].start):
			blow = i
	if blow < 1:
		return []
	# A strike that gives its elbows a way has been looked at as it is played.
	if StrikeRoll.ELBOWS.has(name):
		var as_played: Array = _play(view, draws, ticks.size())
		return _smoothed(view, draws, as_played, as_played, blow)
	# On the long staff's grip the pose is judged as it is played.
	if Moves.of(strike.k.rules.fighters[0].moves[name]).has("swung"):
		var seen: Array = _play(view, draws, ticks.size())
		return _smoothed(view, draws, seen, seen, blow)
	# As it is played from the guard, up to the blow.
	var played: Array = _play(view, draws, blow + 1)
	var arrived: Array = played[blow]
	for again: int in ARRIVING:
		arrived = _draw(view, ticks[blow], true)
	# Back from the blow, each tick from the one after it.
	var back: Array = []
	back.resize(blow + 1)
	back[blow] = arrived
	for i: int in range(blow - 1, -1, -1):
		back[i] = _draw(view, ticks[i], true)
	# And on from it, as the game goes on.
	var on: Array = _play(view, draws, ticks.size())
	var today: Array = on.duplicate()
	for i: int in blow + 1:
		on[i] = _wound(played[i], back[i], smoothstep(0.0, float(blow), float(i)))
	return _smoothed(view, draws, on, today, blow)


# The rows as one flat list, eased, smoothed and held to where today's arms go.
static func _smoothed(view: Node, draws: Array, drawn: Array, today: Array, blow: int) -> Array:
	var ticks: Array = draws.filter(func(draw: Array) -> bool: return draw[3])
	var rows: Array = []
	var chests: Array = []
	for i: int in ticks.size():
		var row: Array = drawn[i]
		rows.append(float(ticks[i][2]))
		rows.append_array(row.slice(0, ArmPlan.WIDE - 1))
		var chest: Array = row.slice(ArmPlan.WIDE - 1)
		chests.append(Quaternion(chest[0], chest[1], chest[2], chest[3]))
	# On the long grip the rows are the strike as played: only what goes out and
	# straight back is levelled, and a turn too far in one tick spread.
	if Moves.of(_moves[ticks[0][4]]).has("swung"):
		ArmSmooth.run(rows, chests, blow + 1)
		for spot: Array in SPREAD.get(ticks[0][4], []):
			ArmSmooth.halfway(rows, chests, spot[0], spot[1] + int(_moves[ticks[0][4]].start))
		for spot: Array in WAYS.get(ticks[0][4], []):
			ArmSmooth.halfway_way(rows, chests, spot[0], spot[1] + int(_moves[ticks[0][4]].start),
					spot[2] if spot.size() > 2 else Vector3.ZERO)
		return rows
	# A strike that gives its elbows a way is left as it was solved.
	if not StrikeRoll.ELBOWS.has(ticks[0][4]):
		_smooth(rows, blow)
	# blow + 1 is the row at the move's start, which the hit-stop is drawn from.
	ArmSmooth.run(rows, chests, blow + 1)
	return ArmRepair.run(view, draws, ticks[0][4], _moves[ticks[0][4]], rows, today, chests, blow + 1)


# A tick of the wind-up: the elbows come over from the guard's way to the blow's,
# and the hands stay as they are played, which solving them again would spin.
static func _wound(played: Array, back: Array, share: float) -> Array:
	var row: Array = ArmPlan.between(played, back, share)
	for arm: int in 2:
		for k: int in [0, 1, 2, 3, 7]:
			row[arm * 8 + k] = played[arm * 8 + k]
	row.append_array(played.slice(ArmPlan.WIDE - 1))
	return row


# Out from the blow both ways, which stays as it was solved: each row no further
# from the one nearer the blow than an arm goes in a tick.
static func _smooth(rows: Array, blow: int) -> void:
	var count: int = rows.size() / ArmPlan.WIDE
	for i: int in range(blow - 1, -1, -1):
		_near(rows, i, i + 1)
		_turned(rows, i, i + 1)
	for i: int in range(blow + 1, count):
		if i == blow + 1:
			_kept(rows, i, blow)
		_near(rows, i, i - 1)


# Before the blow only, a hand turns into the blow's turn over several ticks:
# the game lets it settle in the hold. After the blow the hands are as played.
static func _turned(rows: Array, row: int, to: int) -> void:
	var ticks: float = absf(float(rows[row * ArmPlan.WIDE]) - float(rows[to * ArmPlan.WIDE]))
	for arm: int in 2:
		var here: int = row * ArmPlan.WIDE + 1 + arm * 8
		var there: int = to * ArmPlan.WIDE + 1 + arm * 8
		var turn := Quaternion(rows[here], rows[here + 1], rows[here + 2], rows[here + 3]).normalized()
		var was := Quaternion(rows[there], rows[there + 1], rows[there + 2], rows[there + 3]).normalized()
		var dot: float = was.dot(turn)
		var by: float = 2.0 * acos(minf(absf(dot), 1.0))
		if by <= HAND_TICK * ticks:
			continue
		turn = was.slerp(turn if dot >= 0.0 else -turn, HAND_TICK * ticks / by)
		rows[here] = turn.x
		rows[here + 1] = turn.y
		rows[here + 2] = turn.z
		rows[here + 3] = turn.w


# The tick the hold lets go on: an arm whose hand has not moved keeps the elbow
# the blow held it with.
static func _kept(rows: Array, row: int, held: int) -> void:
	for arm: int in 2:
		var here: int = row * ArmPlan.WIDE + 1 + arm * 8
		var there: int = held * ArmPlan.WIDE + 1 + arm * 8
		var turn := Quaternion(rows[here], rows[here + 1], rows[here + 2], rows[here + 3]).normalized()
		var was := Quaternion(rows[there], rows[there + 1], rows[there + 2], rows[there + 3]).normalized()
		if turn.angle_to(was) > STILL_TURN or absf(float(rows[here + 7]) - float(rows[there + 7])) > STILL_PLACE:
			continue
		for k: int in 3:
			rows[here + 4 + k] = rows[there + 4 + k]


static func _near(rows: Array, row: int, to: int) -> void:
	var ticks: float = absf(float(rows[row * ArmPlan.WIDE]) - float(rows[to * ArmPlan.WIDE]))
	for arm: int in 2:
		var here: int = row * ArmPlan.WIDE + 1 + arm * 8
		var there: int = to * ArmPlan.WIDE + 1 + arm * 8
		var way := Vector3(rows[here + 4], rows[here + 5], rows[here + 6]).normalized()
		var was := Vector3(rows[there + 4], rows[there + 5], rows[there + 6]).normalized()
		var round_by: float = was.angle_to(way)
		if round_by > WAY_TICK * ticks:
			way = ArmSmooth._round(was, way, WAY_TICK * ticks / round_by)
		for k: int in 3:
			rows[here + 4 + k] = way[k]


# Draws a tick and returns what the arms did, as a row without its time. near
# poses it as the tick next to the last one drawn, whichever side it is.
static func _draw(view: Node, tick: Array, near: bool) -> Array:
	var retarget: RefCounted = view.model(0).retarget
	if near:
		retarget.set("_time", float(tick[1].fighters[0].action_tick) - 1.0)
	view.draw_between(tick[0], tick[1], 1.0)
	var row: Array = []
	for hand: Array in retarget.arm_plan.shown:
		var turn: Quaternion = hand[0]
		var way: Vector3 = (hand[1] as Vector3).normalized()
		row.append_array([turn.x, turn.y, turn.z, turn.w, way.x, way.y, way.z, hand[2]])
	row.append(retarget.get("_dropped"))
	# Not written: the smoothing needs it.
	var chest: Quaternion = retarget.arm_plan.chest
	row.append_array([chest.x, chest.y, chest.z, chest.w])
	return row


static func _file(name: String) -> String:
	return name.to_snake_case().replace(" ", "_") + ".gd"


func _write(name: String, key: String, rows: Array, move: Dictionary) -> void:
	var lines: Array[String] = []
	for from: int in range(0, rows.size(), ArmPlan.WIDE):
		var said: PackedStringArray = ["%d" % int(rows[from])]
		for value: float in rows.slice(from + 1, from + ArmPlan.WIDE):
			said.append("%.3f" % value)
		lines.append(",".join(said))
	var file: FileAccess = FileAccess.open(FOLDER + _file(name), FileAccess.WRITE)
	file.store_string("# %s. Written by tests/make_arm_turns.gd.\nconst ENTRY: Array = [\"%s\", [\n\t\t%s], [%d, %d, %d]]\n"
			% [name, key, ",\n\t\t".join(lines), move.start, move.live, move.total])
	file.close()


func _index(names: PackedStringArray) -> void:
	var text: String = "# Written by tests/make_arm_turns.gd: see view/monkey/arm_plan.gd.\nconst TURNS: Dictionary = {\n"
	for name: String in names:
		text += "\t\"%s\": preload(\"arm_turns/%s\").ENTRY,\n" % [name, _file(name)]
	var file: FileAccess = FileAccess.open(INTO, FileAccess.WRITE)
	file.store_string(text + "}\n")
	file.close()
	print("listed %d strikes" % names.size())
