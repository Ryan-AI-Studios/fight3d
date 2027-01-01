# make_turns.gd still gives back the rows in the file: one strike worked out
# again, so that a change to how the view draws cannot go unseen until somebody
# next runs the tool. And every row in the files still matches its key: one that
# does not is silently solved live, slower and not as it was judged.
extends RefCounted

const Tool := preload("res://tests/make_turns.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const Art := preload("res://view/model/art.gd")
const ArmPlan := preload("res://view/monkey/arm_plan.gd")
const Loader := preload("res://data/loader.gd")
const Units := preload("res://view/units.gd")

const NAME: String = "Straight Cut"
const FROZEN: String = "res://tests/frozen"
## Which tables are whose: the turns of Itsuki's sword hand, Shihou's arms.
const TABLES: Dictionary = {"itsuki": ["turns.gd", "turns_more.gd"], "shihou": ["arm_turns.gd"]}


func run(t: RefCounted) -> void:
	_keys(t)
	if Art.manifest("itsuki").is_empty():
		t.skip("art", "no art here, so no turns to work out")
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


# The frozen copy's rows against the frozen numbers, and the game's against its
# own. A move the owner has rebalanced is left to real_data_suite, which warns,
# except in a pull request.
func _keys(t: RefCounted) -> void:
	var home: String = Loader.home
	var asked: bool = OS.get_environment("GITHUB_EVENT_NAME") == "pull_request"
	for who: String in TABLES:
		Loader.home = FROZEN
		var frozen: Dictionary = Loader.load_rules([who, who]).rules.fighters[0]
		Loader.home = "res://data"
		var own: Dictionary = Loader.load_rules([who, who]).rules.fighters[0]
		for folder: String in [FROZEN, "res://view/model"]:
			var fighter: Dictionary = frozen if folder == FROZEN else own
			var stale: Array[String] = []
			for file: String in TABLES[who]:
				var table: Dictionary = (load(folder.path_join(file)) as GDScript).TURNS
				for name: String in table:
					var move: Dictionary = fighter.moves.get(name, {})
					if folder != FROZEN and not asked and not move.is_empty() and move.hash() != frozen.moves.get(name, {}).hash():
						continue
					if move.is_empty() or _stale(who, name, table[name], move, fighter):
						stale.append(name)
			t.ok(stale.is_empty(), "%s: every row in %s matches its key, not: %s" % [who, folder,
					", ".join(stale)])
	Loader.home = home


static func _stale(who: String, name: String, entry: Array, move: Dictionary,
		fighter: Dictionary) -> bool:
	var made: Array = TurnPlan.made_at(entry, move)
	var as_made: Dictionary = move.merged({"start": made[0], "live": made[1], "total": made[2]}, true)
	var height: float = float(fighter.height) / Units.METER
	var key: String = ArmPlan.key(name, as_made, height) if who == "shihou" \
			else TurnPlan.key(as_made, height)
	return key != entry[0]
