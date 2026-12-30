# make_turns.gd still gives back the rows in the file: one strike worked out
# again, so that a change to how the view draws cannot go unseen until somebody
# next runs the tool.
extends RefCounted

const Tool := preload("res://tests/make_turns.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const Art := preload("res://view/model/art.gd")

const NAME: String = "Straight Cut"


func run(t: RefCounted) -> void:
	if Art.manifest("itsuki").is_empty():
		t.ok(true, "no art here, so no turns to work out")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var strike := Strike.new()
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	view.model(0).retarget.wrist.plan.finding = true
	var start: int = int(strike.moves[NAME].start)
	var met: Array = Tool._met(strike, NAME)
	Tool._missed = false
	var found: Dictionary = Tool._found(strike, view, NAME, met, start)
	var missed: bool = Tool._missed
	# Put back before anything that can fail.
	view.queue_free()
	MatchView.models = models
	t.ok(not missed, "make_turns meets every tick of %s" % NAME)
	if missed:
		return
	var rows: Array = TurnPlan.TURNS[NAME][1]
	var kept: Array[String] = []
	for i: int in range(0, rows.size(), TurnPlan.WIDE):
		kept.append("%d,%.3f,%.3f,%.3f,%.3f,%.1f" % ([int(rows[i])] + rows.slice(i + 1, i + 6)))
	var made: Array[String] = []
	for tick: int in met:
		made.append("%d,%s" % [tick - start, Tool._said(found[tick])])
	var differ: Array = range(maxi(made.size(), kept.size())).filter(
			func(i: int) -> bool: return i >= made.size() or i >= kept.size() or made[i] != kept[i])
	var first: String = ""
	if not differ.is_empty():
		var at: int = differ[0]
		first = ", first %s" % (made[at] if at < made.size() else "missing: " + kept[at])
	t.ok(differ.is_empty(), "make_turns gives back %s's rows, not on %d of %d%s" % [NAME, differ.size(),
			kept.size(), first])
