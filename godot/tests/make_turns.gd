# Writes view/model/turns.gd: the easiest turn of Itsuki's sword hand on every
# tick of every cut, each worked out from the first live one, both ways. Run it again after a
# change to a strike's pose. Needs the private art:
# godot --headless --path godot --script res://tests/make_turns.gd
extends SceneTree

const Strike := preload("res://tests/strike_kit.gd")
const Units := preload("res://view/units.gd")
const MatchView := preload("res://view/match_view.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")

const INTO: String = "res://view/model/turns.gd"

var _missed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var strike := Strike.new()
	var view := MatchView.new()
	root.add_child(view)
	view.build(strike.k.rules)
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
		if move.kind == "kick":
			continue
		# Out from the first live tick both ways, each tick near the one before.
		var start: int = int(move.start)
		# A move is left before its last ticks, and first seen at its second.
		var met: Array = _met(strike, name)
		if not start in met:
			printerr("%s never shows its first live tick" % name)
			_missed = true
			continue
		var found: Dictionary = {start: _solve(strike, view, name, start, [])}
		var after: int = met.find(start)
		for i: int in range(after - 1, -1, -1):
			found[met[i]] = _solve(strike, view, name, met[i], found[met[i + 1]])
		for i: int in range(after + 1, met.size()):
			found[met[i]] = _solve(strike, view, name, met[i], found[met[i - 1]])
		var keys: Array[String] = []
		for tick: int in met:
			keys.append("%d,%s" % [tick - start, _said(found[tick])])
		var rows: Array[String] = []
		for from: int in range(0, keys.size(), 3):
			rows.append(", ".join(keys.slice(from, from + 3)))
		var height: float = float(strike.k.rules.fighters[0].height) / Units.METER
		lines.append("\t\"%s\": [\"%s\", [\n\t\t%s]]," % [name, TurnPlan.key(move, height),
				",\n\t\t".join(rows)])
		print(name)
	var arms: Vector2 = view.model(0).retarget.wrist.plan.arms
	var text: String = FileAccess.get_file_as_string(INTO)
	var cut: int = text.find("const ARMS")
	var file: FileAccess = FileAccess.open(INTO, FileAccess.WRITE) if cut >= 0 and not _missed else null
	if file == null:
		printerr("turns.gd was not written: no place in it to write, or a tick was never met")
		quit(1)
		return
	file.store_string(text.substr(0, cut) + "const ARMS: Array = [%.4f, %.4f]\n" % [arms.x, arms.y]
			+ "const REST: Array = [%s]\n" % _said(rest)
			+ "const TURNS: Dictionary = {\n%s\n}\n" % "\n".join(lines))
	file.close()
	print("wrote %d strikes" % lines.size())
	quit()


# The attack ticks a play of the move shows, in order.
func _met(strike: RefCounted, name: String) -> Array:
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
func _solve(strike: RefCounted, view: Node, name: String, at: int, near: Array) -> Array:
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


func _said(held: Array) -> String:
	var hand: Quaternion = held[0]
	return "%.3f,%.3f,%.3f,%.3f,%.1f" % [hand.x, hand.y, hand.z, hand.w, held[1]]
