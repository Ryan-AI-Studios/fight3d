# How far a finished model's drawn blade or foot is from the flash of each hit,
# every move played from its first tick. Needs the private art:
# godot --headless --path godot --script res://tests/measure_contact_model.gd
# Not part of verify.
extends SceneTree

const Measure := preload("res://tests/contact_measure.gd")
const Art := preload("res://view/model/art.gd")
const ModelFighter := preload("res://view/model/model_fighter.gd")
const Units := preload("res://view/units.gd")

## The farthest the flash may be from what is drawn, as the stand-in's tests ask.
const LIMIT: float = 0.27


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var measure := Measure.new()
	var named: String = String(measure.rules.fighters[0].name).to_lower()
	var art: Dictionary = Art.manifest(named)
	if art.is_empty():
		print("SKIPPED: the private art is not here, so nothing was measured or checked")
		measure.free_bodies()
		quit()
		return
	var model := ModelFighter.new()
	root.add_child(model)
	model.build(art, float(measure.rules.fighters[0].height) / Units.METER, Color.WHITE)
	var rows: Array = []
	for entry: Array in measure.moves():
		if String(measure.rules.fighters[entry[0]].name).to_lower() == named:
			rows.append(_move(measure, model, entry[0], entry[1]))
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.most > b.most)
	var over: int = 0
	print("%-18s %6s %6s %6s %6s  %s" % ["move, cm", "flash", "first", "short", "stand", "worst case"])
	for row: Dictionary in rows:
		over += int(row.most > LIMIT)
		print("%-18s %6.1f %6.1f %6.1f %6.1f  %s" % [row.name, row.most * 100.0, row.first * 100.0,
				row.short * 100.0, row.stand * 100.0, row.at])
	print("contact: %d moves over %.0f cm" % [over, LIMIT * 100.0])
	model.free()
	measure.free_bodies()
	quit(1 if over > 0 else 0)


# flash and first: from the flash to the drawn model, at worst and on the first
# live tick. short: the model's point from the stand-in's. stand: the stand-in's own.
func _move(measure: Measure, model: ModelFighter, who: int, name: String) -> Dictionary:
	var move: Dictionary = measure.rules.fighters[who].moves[name]
	var row: Dictionary = {"name": name, "most": 0.0, "first": 0.0, "short": 0.0, "stand": 0.0, "at": ""}
	for target: String in Measure.TARGETS:
		var full: int = measure._farthest(who, move, target)
		if full < 0:
			continue
		var close: int = mini(2 * int(measure.rules.movement.body_radius), full)
		for distance: int in [close, (close + full) / 2, full]:
			model.retarget.reset()
			for tick: int in range(1, int(move.start) + int(move.live)):
				var on: int = tick - int(move.start)
				var case: Dictionary = measure._case(who, move, target, distance, on)
				var body: Node3D = measure._bodies[who][0]
				var fighter: Dictionary = measure._state(who, move, target, distance, on).fighters[0]
				model.transform = body.transform
				model.follow(body.call("joints"), fighter, move, float(tick) - 1.0, float(tick) - 1.0,
						case.chest)
				# Only a tick that hits draws a flash.
				if on < 0 or not case.hit:
					continue
				var apart: float = _apart(model, move, case.flash)
				if apart > row.most:
					row.most = apart
					row.at = "%s at %d, live tick %d" % [target, distance, on]
				if on == 0:
					row.first = maxf(row.first, apart)
				row.short = maxf(row.short, model.retarget.missing)
				row.stand = maxf(row.stand, case.placed)
	return row


func _apart(model: ModelFighter, move: Dictionary, flash: Vector3) -> float:
	var parts: Array = []
	if move.kind != "kick":
		var blade: Transform3D = model.transform * model.weapon.transform
		# The blade itself starts just past the guard.
		parts.append([blade * Vector3(0.0, 0.0, -0.07), blade * Vector3(0.0, 0.0, -1.1)])
	else:
		var rig: RefCounted = model.retarget.rig
		var ankle: Vector3 = model.transform * (rig.at("RightFoot") as Vector3)
		# The shoe mesh reaches this far past the toe bone.
		var toe: Vector3 = model.transform * ((rig.at("RightToes") as Vector3)
				+ (rig.turned("RightFoot") as Basis).x.normalized() * 0.16)
		var ball: Vector3 = model.transform * (rig.at("RightToes") as Vector3)
		parts.append([ankle, ball])
		parts.append([ball, toe])
		if move.direction == "up":
			parts.append([model.transform * (rig.at("RightLowerLeg") as Vector3), ankle])
	var least: float = INF
	for part: Array in parts:
		least = minf(least, flash.distance_to(
				Geometry3D.get_closest_point_to_segment(flash, part[0], part[1])))
	return least
