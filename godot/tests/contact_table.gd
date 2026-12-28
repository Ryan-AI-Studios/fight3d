# Prints the contact distances of every move. Not a suite. Run headless with
# --script res://tests/contact_table.gd, and -- full for every case.
extends SceneTree

const Measure := preload("res://tests/contact_measure.gd")


func _initialize() -> void:
	var names: Array[String] = ["itsuki", "itsuki"]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--fighters="):
			names.assign(arg.get_slice("=", 1).split(","))
	var measure := Measure.new(preload("res://data/loader.gd").load_rules(names).rules)
	measure.cross = OS.get_cmdline_user_args().has("--cross")
	var full: bool = OS.get_cmdline_user_args().has("full")
	print("move | fixed: first/worst | flash: first/worst | gap to body | worst case | height off")
	for entry: Array in measure.moves():
		var cases: Array = measure.measure(entry[0], entry[1])
		var worst: Dictionary = {"fixed": 0.0, "placed": 0.0, "gap": 0.0, "height": 0.0}
		var first: Dictionary = {"fixed": 0.0, "placed": 0.0}
		var at: String = ""
		var centred: float = 0.0
		for case: Dictionary in cases:
			if case.get("side", 0) == 0:
				centred = maxf(centred, case.placed)
			if full:
				print("  %s %s %s %d: fixed %.2f placed %.2f gap %.2f height %.2f" % [entry[1], case.target,
						case.reach, case.tick, case.fixed, case.placed, case.gap, case.height])
			if case.tick == 0:
				first.fixed = maxf(first.fixed, case.fixed)
				first.placed = maxf(first.placed, case.placed)
			if case.placed >= worst.placed:
				at = "%s %s tick %d" % [case.target, case.reach, case.tick]
			for key: String in ["fixed", "placed", "gap"]:
				worst[key] = maxf(worst[key], case[key])
			if absf(case.height) > absf(worst.height) and case.target == "standing":
				worst.height = case.height
		print("%s%s | %.2f/%.2f | %.2f/%.2f | %.2f | %s | %+.2f | %.2f" % ["OVER " if worst.placed > 0.27 else "",
				entry[1], first.fixed, worst.fixed, first.placed, worst.placed, worst.gap, at, worst.height, centred])
	measure.free_bodies()
	quit()
