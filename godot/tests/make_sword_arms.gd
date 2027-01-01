# Writes view/model/sword_arms.gd: what the arm solver answers at each tick of the
# planned strikes, evened over the ticks round it. Not a suite. Needs the art.
extends SceneTree

const ArmDraws := preload("res://tests/arm_draws.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const SwordPlan := preload("res://view/model/sword_plan.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const Units := preload("res://view/units.gd")

const INTO: String = "res://view/model/sword_arms.gd"
## The strikes that visibly twitch without one, in a part that holds or creeps, each
## with the ticks it hands back to looking in, where the arm travels far anyway.
const PLANNED: Dictionary = {
	"Heaven Splitter": {"when": [-1, 26, 28], "far": APART},
}
## Planned from the other this far off, as near as the strikes land.
const APART: int = 16000
## Ticks on either side that a tick is evened with.
const EVEN: int = 3


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var models: bool = MatchView.models
	MatchView.models = true
	SwordPlan.finding = true
	var strike := Strike.new(["itsuki", "shihou"])
	var view := MatchView.new()
	root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	var model: Node3D = view.model(0)
	var text: String = "# Made by tests/make_sword_arms.gd: see view/model/sword_plan.gd.\n" \
			+ "extends RefCounted\n\n## The arms it was made for, upper and lower, in meters.\nconst LENGTHS: Array = [%.3f, %.3f]\nconst ARMS: Dictionary = {\n" \
			% [model.retarget.wrist.plan.arms.x, model.retarget.wrist.plan.arms.y]
	for name: String in PLANNED:
		var move: Dictionary = strike.moves[name]
		model.reset()
		var draws: Array = ArmDraws.of(strike, name, PLANNED[name].far)
		view.draw_between(draws[0][0], draws[0][0], 1.0)
		var seen: Array = []
		seen.resize(int(move.total) + 1)
		for draw: Array in draws:
			var tick: int = draw[2]
			if not draw[3] or tick > int(move.total):
				view.draw_between(draw[0], draw[1], 1.0)
				continue
			# Every tenth of it: an answer may come and go inside one tick.
			var row: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
			for part: int in range(1, 11):
				view.draw_between(draw[0], draw[1], part / 10.0)
				for k: int in SwordPlan.WIDE:
					var value: float = float(model.retarget.arms.found[k])
					if absf(value) > absf(row[k]):
						row[k] = value
			seen[tick] = row
		for tick: int in seen.size():
			if seen[tick] == null:
				seen[tick] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		# The most asked for round about first, then evened: no tick is given less
		# than it asked for itself, and the arm comes out early and goes back late.
		var most: Array = []
		for tick: int in seen.size():
			var row: Array = []
			for k: int in SwordPlan.WIDE:
				var best: float = 0.0
				for by: int in range(-EVEN, EVEN + 1):
					var value: float = float(seen[clampi(tick + by, 0, seen.size() - 1)][k])
					if absf(value) > absf(best):
						best = value
				row.append(best)
			most.append(row)
		var when: Array = PLANNED[name].when
		text += "\t\"%s\": [[%d, %d, %d], [\n" % [name, move.start, move.live, move.total]
		for tick: int in seen.size():
			var line: String = "\t\t"
			for k: int in SwordPlan.WIDE:
				var sum: float = 0.0
				for by: int in range(-EVEN, EVEN + 1):
					sum += float(most[clampi(tick + by, 0, most.size() - 1)][k])
				line += "%.3f," % (sum / (2 * EVEN + 1)) + (" " if k < SwordPlan.WIDE - 1 else "")
			text += line + "\n"
		text += "\t], \"%s\", %s],\n" % [TurnPlan.key(move,
				float(strike.k.rules.fighters[0].height) / Units.METER), str(when)]
		print(name)
	SwordPlan.finding = false
	MatchView.models = models
	var into := FileAccess.open(INTO, FileAccess.WRITE)
	if into == null:
		printerr("Cannot write %s: %s" % [INTO, error_string(FileAccess.get_open_error())])
		quit(1)
		return
	into.store_string(text + "}\n")
	quit()
