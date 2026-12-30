# The game's own numbers, which are the owner's to change: only what must hold
# whatever they are. Every other suite plays with tests/frozen.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const MoveLoader := preload("res://data/move_loader.gd")
const Strike := preload("res://tests/strike_kit.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const ArmChecks := preload("res://tests/arm_checks.gd")
const ModelSuite := preload("res://tests/model_suite.gd")
const Units := preload("res://view/units.gd")


func run(t: Check) -> void:
	var frozen: String = Loader.home
	Loader.home = "res://data"
	for who: String in ["itsuki", "shihou"]:
		var loaded: Dictionary = Loader.load_rules([who, who])
		t.equal(loaded.error, "", who + ": the data loads")
		if loaded.error == "":
			_moves(t, who, loaded.rules.fighters[0])
	TurnPlan.read("res://view/model")
	await _turns(t)
	TurnPlan.read(frozen)
	Loader.home = frozen


# The game's own turns against its own numbers. A plan out of date is a warning
# on the owner's machine, so that balancing stays possible; in CI it fails, as do
# arms that cannot follow, so that neither is merged.
func _turns(t: Check) -> void:
	var strike := Strike.new()
	var height: float = float(strike.k.rules.fighters[0].height) / Units.METER
	var ci: bool = OS.get_environment("CI") != ""
	for name: String in TurnPlan.TURNS:
		if not TurnPlan.is_stale(name, strike.moves[name], height):
			continue
		var said: String = "%s: the planned arms are out of date; save the number through the balance table" % name
		if OS.get_environment("GITHUB_EVENT_NAME") == "pull_request":
			t.ok(false, said)
		else:
			print("Warning: " + said)
	if not ci:
		return
	var skeleton: Skeleton3D = ModelSuite._skeleton()
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(skeleton)
	await tree.process_frame
	ArmChecks.run(t, strike, TurnPlan.TURNS.keys(), skeleton, "the game's own numbers")
	skeleton.free()


func _moves(t: Check, who: String, fighter: Dictionary) -> void:
	# No strike comes out before a heavy stagger is over.
	for move: Dictionary in fighter.moves.values():
		if move.kind in ["horizontal", "vertical", "kick"]:
			t.ok(int(move.start) > MoveLoader.HEAVY_ADVANTAGE, "%s: %s starts later than %d ticks"
					% [who, move.name, MoveLoader.HEAVY_ADVANTAGE])
	var names: Array[String] = [who, who]
	var most: int = 0
	var said: String = ""
	for distance: int in [9000, 12000, 15000, 18000]:
		var strike := Strike.new(names)
		most = maxi(most, strike.route(fighter.easy_combo, distance).size())
		said = strike.error if strike.error != "" else said
	t.equal(most, (fighter.easy_combo as Array).size(), "%s: the easy combo connects %s" % [who, said])
