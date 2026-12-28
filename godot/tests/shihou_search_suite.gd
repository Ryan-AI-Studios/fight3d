# The combo search over Shihou's moves, with and without Energy, against himself
# and against Itsuki, and the page's easy combo performed.
extends "res://tests/search_suite.gd"

const Easy: Array = ["Skyhook", "Lazy Swing", "Other Way"]


func run(t: Check) -> void:
	for other: String in ["shihou", "itsuki"]:
		var names: Array[String] = ["shihou", other]
		s = Strike.new(names)
		k = s.k
		var hits: Array = s.route(Easy, 15000)
		t.equal([hits.size(), s.error], [3, ""], "the easy combo lands on " + other)
		_least = 1
		_spending = false
		_routes.clear()
		_search(t, k.rules.combat.combo_damage_limit)
		t.ok(_routes.has(" > ".join(PackedStringArray(Easy))), "the search finds the easy combo too")
		var strongest: Array = _routes.keys()
		strongest.sort_custom(func(a: String, b: String) -> bool: return _routes[a] > _routes[b])
		for route: String in strongest.slice(0, 5):
			print("  Shihou on %s: %d  %s" % [other, _routes[route], route])
		var best: int = _best.damage
		_spending = true
		s.moves = k.rules.fighters[0].moves
		_search(t, k.rules.combat.combo_damage_limit_energy)
		t.ok(_best.damage > best, "Energy adds to the best combo: %d over %d" % [_best.damage, best])
