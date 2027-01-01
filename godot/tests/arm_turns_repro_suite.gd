# make_arm_turns.gd still gives back the rows in the file: two strikes worked out
# again, so that a change to how the view draws cannot go unseen until somebody
# next runs the tool. Mountain Fall's also hold the front thumb to the guard's way.
extends RefCounted

const Tool := preload("res://tests/make_arm_turns.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const ArmPlan := preload("res://view/monkey/arm_plan.gd")
const ArmTurns := preload("res://view/model/arm_turns.gd")
const Art := preload("res://view/model/art.gd")

const NAMES: Array = ["Felled Tree", "Mountain Fall"]


func run(t: RefCounted) -> void:
	if Art.manifest("shihou").is_empty():
		t.skip("art", "no art here, so no arms to work out")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var strike := Strike.new(["shihou", "itsuki"])
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	view.model(0).retarget.arm_plan.finding = true
	Tool._moves = strike.k.rules.fighters[0].moves
	for name: String in NAMES:
		var made: Array = Tool._rows(strike, view, name)
		var kept: Array = ArmTurns.TURNS[name][1]
		var differ: Array = range(maxi(made.size(), kept.size())).filter(
				func(i: int) -> bool: return _off(made, kept, i))
		t.ok(differ.is_empty(), "make_arm_turns gives back %s's rows, not on %d of %d numbers%s" % [name,
				differ.size(), kept.size(),
				"" if differ.is_empty() else ", first on row %d" % (int(differ[0]) / ArmPlan.WIDE)])
	view.queue_free()
	MatchView.models = models


func _off(made: Array, kept: Array, i: int) -> bool:
	return i >= made.size() or i >= kept.size() or "%.3f" % made[i] != "%.3f" % kept[i]
