# Prints the contact distances of every move. Not a suite. Run headless with
# --script res://tests/contact_table.gd, and -- full for every case.
extends SceneTree

const Measure := preload("res://tests/contact_measure.gd")


func _initialize() -> void:
	var measure := Measure.new()
	var full: bool = OS.get_cmdline_user_args().has("full")
	print("move | fixed: first/worst | flash: first/worst | gap to body | worst case | height off")
	for entry: Array in measure.moves():
		if entry[0] > 0 and measure.rules.fighters[entry[0]].name == measure.rules.fighters[0].name:
			continue
		var cases: Array = measure.measure(entry[0], entry[1])
		var worst: Dictionary = {"fixed": 0.0, "placed": 0.0, "gap": 0.0, "height": 0.0}
		var first: Dictionary = {"fixed": 0.0, "placed": 0.0}
		var at: String = ""
		for case: Dictionary in cases:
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
		print("%s | %.2f/%.2f | %.2f/%.2f | %.2f | %s | %+.2f" % [entry[1], first.fixed, worst.fixed,
				first.placed, worst.placed, worst.gap, at, worst.height])
	measure.free_bodies()
	quit()
