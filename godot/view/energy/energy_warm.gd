# Draws what Energy adds to the effects once while the match loads, behind the
# cover, so that no shader is first built in the middle of a fight.
extends RefCounted

const Flat := preload("res://view/energy/flat.gd")
const Burst := preload("res://view/energy/burst.gd")

const FRAMES: int = 6


static func run(effects: Node3D, view: Node3D, at: Vector3) -> void:
	var flat := Flat.new()
	effects.add_child(flat)
	flat.color = Color(0.3, 0.4, 1.0, 0.5)
	flat.stroke(at, at + Vector3.UP, 0.5, Vector3.BACK)
	flat.flush()
	var burst := Burst.new()
	effects.add_child(burst)
	burst.show_at(at, Burst.RISE[0], Color.BLUE, false)
	for i: int in 2:
		var model: Node3D = view.model(i)
		if model != null:
			model.energy(1.0)
	for frame: int in FRAMES:
		effects.get("screen").call("hold_drain", 1.0 - frame * 0.1, Color.BLUE)
		effects.call("advance", 1.0 / 60.0)
		await effects.get_tree().process_frame
		if not effects.is_inside_tree():
			return
	effects.get("screen").call("hold_drain", 0.0, Color.BLUE)
	effects.get("screen").call("clear")
	for i: int in 2:
		var model: Node3D = view.model(i)
		if model != null:
			model.energy(0.0)
	flat.queue_free()
	burst.queue_free()
