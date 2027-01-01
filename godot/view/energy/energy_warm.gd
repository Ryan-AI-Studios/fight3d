# Draws what Energy adds to the effects once while the match loads, behind the
# cover, so that no shader is first built in the middle of a fight.
extends RefCounted

const Flat := preload("res://view/energy/flat.gd")
const Burst := preload("res://view/energy/burst.gd")
const PalmGlow := preload("res://view/energy/palm_glow.gd")
const ChargeMist := preload("res://view/energy/charge_mist.gd")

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
	var palm := PalmGlow.new()
	effects.add_child(palm)
	palm.show_at(at, Color.BLUE)
	var mist := ChargeMist.new()
	effects.add_child(mist)
	mist.show_at(at, Color.BLUE, 1.0, true, 0.0, 1.0)
	for i: int in 2:
		var model: Node3D = view.model(i)
		if model != null:
			model.energy(1.0)
	view.ready_echoes(true, at)
	for frame: int in FRAMES:
		effects.get("screen").call("hold_drain", 1.0 - frame * 0.1, Color.BLUE)
		effects.call("advance", 1.0 / 60.0)
		await effects.get_tree().process_frame
		if not is_instance_valid(effects) or not effects.is_inside_tree():
			# Cut short, the copies would otherwise stay held back from the picture.
			if is_instance_valid(view):
				view.ready_echoes(false, at)
			return
	effects.get("screen").call("hold_drain", 0.0, Color.BLUE)
	effects.get("screen").call("clear")
	view.ready_echoes(false, at)
	for i: int in 2:
		var model: Node3D = view.model(i)
		if model != null:
			model.energy(0.0)
	flat.queue_free()
	burst.queue_free()
	palm.queue_free()
	mist.queue_free()
