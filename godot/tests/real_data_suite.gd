# The game's own numbers, which are the owner's to change: only what must hold
# whatever they are. Every other suite plays with tests/frozen.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const MoveLoader := preload("res://data/move_loader.gd")
const Strike := preload("res://tests/strike_kit.gd")


func run(t: Check) -> void:
	var frozen: String = Loader.home
	Loader.home = "res://data"
	for who: String in ["itsuki", "shihou"]:
		var loaded: Dictionary = Loader.load_rules([who, who])
		t.equal(loaded.error, "", who + ": the data loads")
		if loaded.error == "":
			_moves(t, who, loaded.rules.fighters[0])
	Loader.home = frozen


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
