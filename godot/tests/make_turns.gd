# Writes view/model/turns.gd: the easiest turn of Itsuki's sword hand on every
# tick of every cut, each worked out from the first live one, both ways. Run it again after a
# change to a strike's pose. Needs the private art:
# godot --headless --path godot --script res://tests/make_turns.gd
# For the balance table, only some cuts, from a copy of the data into a copy of
# the two files: -- --moves=A,B --data=FOLDER --into=FOLDER
extends SceneTree

const Strike := preload("res://tests/strike_kit.gd")
const Units := preload("res://view/units.gd")
const Loader := preload("res://data/loader.gd")
const MatchView := preload("res://view/match_view.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const ModelSuite := preload("res://tests/model_suite.gd")
const TickClock := preload("res://tests/tick_clock.gd")

const INTO: String = "res://view/model/turns.gd"
## The strikes that no longer fit under one prompt of a review go here.
const MORE: String = "res://view/model/turns_more.gd"
const MOST: int = 14000

static var _missed: bool = false
# What the command line asks for, and the folder the two files are in.
var _said_args: Dictionary = {}
var _only := PackedStringArray()
var _folder: String = INTO.get_base_dir()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	for word: String in OS.get_cmdline_user_args():
		_said_args[word.get_slice("=", 0)] = word.substr(word.find("=") + 1)
	Loader.home = _said_args.get("--data", Loader.home)
	_folder = _said_args.get("--into", _folder)
	_only = String(_said_args.get("--moves", "")).split(",", false)
	var strike := Strike.new()
	var view := MatchView.new()
	root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	var model: Node = view.model(0)
	if model == null:
		print("SKIPPED: the private art is not here, so no turns were found")
		quit()
		return
	model.retarget.wrist.plan.finding = true
	strike.k.reset()
	model.reset()
	view.draw_between(strike.k.state, strike.k.state, 1.0)
	var rest: Array = model.retarget.wrist.shown
	var lines: Array[String] = []
	for name: String in strike.moves:
		var move: Dictionary = strike.moves[name]
		if move.kind == "kick" or not (_only.is_empty() or _only.has(name)):
			continue
		# Out from the first live tick both ways, each tick near the one before.
		var start: int = int(move.start)
		# A move is left before its last ticks, and first seen at its second.
		var met: Array = _met(strike, name)
		if not start in met:
			printerr("%s never shows its first live tick" % name)
			_missed = true
			continue
		var found: Dictionary = _found(strike, view, name, met, start)
		var keys: Array[String] = []
		for tick: int in met:
			keys.append("%d,%s" % [tick - start, _said(found[tick])])
		var rows: Array[String] = []
		for from: int in range(0, keys.size(), 3):
			rows.append(", ".join(keys.slice(from, from + 3)))
		var height: float = float(strike.k.rules.fighters[0].height) / Units.METER
		lines.append("\t\"%s\": [\"%s\", [\n\t\t%s], [%d, %d, %d]]," % [name,
				TurnPlan.key(move, height), ",\n\t\t".join(rows), move.start, move.live, move.total])
		print(name)
	if not _only.is_empty():
		_replace(lines)
		return
	var arms: Vector2 = view.model(0).retarget.wrist.plan.arms
	var first: int = 0
	var length: int = 0
	while first < lines.size() and length + lines[first].length() < MOST:
		length += lines[first].length()
		first += 1
	var head: String = _filled(INTO, "const ARMS", "const ARMS: Array = [%.4f, %.4f]\n" % [arms.x, arms.y]
			+ "const REST: Array = [%s]\n" % _said(rest), lines.slice(0, first))
	var tail: String = _filled(MORE, "const TURNS", "", lines.slice(first))
	# Neither is written unless both can be.
	var files: Array = [FileAccess.open(INTO, FileAccess.READ_WRITE), FileAccess.open(MORE, FileAccess.READ_WRITE)]
	if _missed or head == "" or tail == "" or files.has(null):
		printerr("the turns were not written: no place to write, or a tick was never met")
		quit(1)
		return
	for i: int in 2:
		var file: FileAccess = files[i]
		file.resize(0)
		file.store_string([head, tail][i])
		file.close()
	print("wrote %d strikes" % lines.size())
	quit()


# The hand on each of these ticks, by tick. tests/turns_repro_suite.gd asks it too.
static func _found(strike: RefCounted, view: Node, name: String, met: Array,
		start: int) -> Dictionary:
	var found: Dictionary = {start: _solve(strike, view, name, start, [])}
	var after: int = met.find(start)
	for i: int in range(after - 1, -1, -1):
		found[met[i]] = _solve(strike, view, name, met[i], found[met[i + 1]])
	for i: int in range(after + 1, met.size()):
		found[met[i]] = _solve(strike, view, name, met[i], found[met[i - 1]])
	_still(found, met, start)
	return found


# Puts the new entries in the old ones' places and leaves the rest as it is.
func _replace(lines: Array[String]) -> void:
	var paths: Array = [_folder + "/turns.gd", _folder + "/turns_more.gd"]
	var texts: Array = paths.map(FileAccess.get_file_as_string)
	var placed: int = 0
	for line: String in lines:
		# The entry's own first words, taken as they are: a name is not a pattern.
		var opening: String = "\n" + line.substr(0, line.find("\": [") + 4)
		for i: int in 2:
			var from: int = texts[i].find(opening)
			var to: int = texts[i].find("]],", from) if from >= 0 else -1
			if to >= 0:
				texts[i] = texts[i].substr(0, from + 1) + line + texts[i].substr(to + 3)
				placed += 1
				break
	if _missed or placed != _only.size():
		printerr("the turns were not written: a cut was never met, or had no entry")
		quit(1)
		return
	for i: int in 2:
		var file: FileAccess = FileAccess.open(paths[i], FileAccess.WRITE)
		file.store_string(texts[i])
		file.close()
	print("wrote %d strikes" % placed)
	quit()


# Outside the swing, a tick that turns the hand and straight back is put halfway
# between its neighbours: the rule tests/model_suite.gd holds the tables to.
static func _still(found: Dictionary, met: Array, start: int) -> void:
	# Putting one tick right can leave its neighbour going there and back.
	for again: int in met.size():
		var moved: bool = false
		for i: int in range(1, met.size() - 1):
			var before: Quaternion = found[met[i - 1]][0]
			var here: Quaternion = found[met[i]][0]
			var after: Quaternion = found[met[i + 1]][0]
			var first: float = before.angle_to(here)
			var next: float = here.angle_to(after)
			if absi(met[i] - start) > ModelSuite.SWING and minf(first, next) > deg_to_rad(ModelSuite.SHAKE) \
					and before.angle_to(after) < 0.4 * maxf(first, next):
				found[met[i]] = [before.slerp(after, 0.5), found[met[i]][1]]
				moved = true
		if not moved:
			return


# A file with new numbers from the line that starts them, its head as it was, or
# "" where it has no such line.
func _filled(path: String, start: String, before: String, lines: Array[String]) -> String:
	var text: String = FileAccess.get_file_as_string(path)
	var cut: int = text.find(start)
	if cut < 0:
		return ""
	return text.substr(0, cut) + before + "const TURNS: Dictionary = {\n%s\n}\n" % "\n".join(lines)


# The attack ticks a play of the move shows, in order.
static func _met(strike: RefCounted, name: String) -> Array:
	var found: Array = []
	strike.begin(name, 16000)
	for tick: int in int(strike.moves[name].total):
		strike.k.hold(0, 0)
		var on: int = int(strike.k.fighter(0).attack_tick)
		# In the air the action is the jump's; the attack's tick counts all the same.
		if on > (0 if found.is_empty() else int(found[-1])):
			found.append(on)
	return found


# The move played up to an attack tick, and the hand as found at it.
static func _solve(strike: RefCounted, view: Node, name: String, at: int, near: Array) -> Array:
	var model: Node = view.model(0)
	var wrist: RefCounted = model.retarget.wrist
	strike.begin(name, 16000)
	model.reset()
	wrist.plan.near = []
	view.draw_between(strike.k.state, strike.k.state, 1.0)
	for tick: int in int(strike.moves[name].total):
		var older: Dictionary = strike.k.state.duplicate(true)
		strike.k.hold(0, 0)
		var on: int = int(strike.k.fighter(0).attack_tick)
		if on == at:
			wrist.reset()
			wrist.plan.near = near
		view.draw_between(older, strike.k.state, 1.0)
		if on == at:
			return wrist.shown
	printerr("%s never reaches tick %d" % [name, at])
	_missed = true
	return near


static func _said(held: Array) -> String:
	var hand: Quaternion = held[0]
	return "%.3f,%.3f,%.3f,%.3f,%.1f" % [hand.x, hand.y, hand.z, hand.w, held[1]]
