# Puts the Ultimate's scene on the match view's bodies and camera.
extends RefCounted

const Scene := preload("res://view/energy/ultimate_scene.gd")
const Looks := preload("res://view/energy/looks.gd")
const Units := preload("res://view/units.gd")
const Final := preload("res://view/final/final_scene.gd")
const FinalLooks := preload("res://view/final/looks.gd")


## What ultimate_scene.gd says of the two bodies, with "who" strikes, or {} when
## no scene plays. view is the match view. The Final Stroke's scene is asked for
## here too, and comes from final_scene.gd.
static func bodies(view: Node3D, state: Dictionary, blend: float) -> Dictionary:
	var who: int = Final.striker(state) if Final.playing(state) else Scene.striker(state)
	if who < 0:
		return {}
	var rules: Dictionary = view.rules()
	var heights: Array[float] = []
	for i: int in 2:
		heights.append(float(rules.fighters[state.fighters[i].who].height) / Units.METER)
	# Without a model the scabbard is where one would hang it.
	var mouth := Vector3(0.14, heights[who] * 0.53, -0.17)
	var along := Vector3(0.85, 0.45, 0.0).normalized()
	var model: Node3D = view.model(who)
	if model != null and model.weapon != null:
		var found: Array[Vector3] = model.sheath_mouth()
		mouth = found[0]
		along = found[1]
	if Final.playing(state):
		return FinalLooks.of(state, rules, who).scene.bodies(Final.time(state, rules, blend), state,
				rules, heights, mouth, along)
	var look: Dictionary = Looks.playing(state, rules)
	if look.is_empty():
		return {}
	var out: Dictionary = look.scene.bodies(Scene.time(state, rules, blend),
			state, rules, heights, mouth, along)
	out.who = who
	return out


## A fighter as the scene's poses take it: standing, whatever it was doing, or
## in the action the pose names.
static func idle(fighter: Dictionary, pose: Dictionary = {}) -> Dictionary:
	var out: Dictionary = fighter.duplicate()
	out.merge({"action": pose.get("action", "idle"), "action_tick": pose.get("action_tick", 1), "attack": "", "attack_tick": 0,
			"counter_tick": 0, "parried": 0, "y": 0, "vx": 0, "vz": 0, "scene": true}, true)
	return out


## Takes the camera over while a scene plays, and gives it back after.
static func aim(camera: Camera3D, scene: Dictionary, state: Dictionary, rules: Dictionary,
		blend: float) -> void:
	if scene.is_empty():
		camera.fov = camera.FIELD_OF_VIEW
		return
	if scene.has("final"):
		var heights: Array[float] = []
		for i: int in 2:
			heights.append(float(rules.fighters[state.fighters[i].who].height) / Units.METER)
		var view_of: Dictionary = FinalLooks.of(state, rules, scene.who).scene.shot(
				Final.time(state, rules, blend), state, rules, heights)
		camera.fov = view_of.fov
		camera.position = view_of.from
		camera.look_at(view_of.to)
		return
	# The fight camera has just been placed: the scene stays on its side.
	var side: Vector3 = camera.position - (scene.at[0] as Vector3)
	side.y = 0.0
	var who: int = scene.who
	var height: float = float(rules.fighters[state.fighters[who].who].height) / Units.METER
	var shot: Dictionary = Looks.playing(state, rules).scene.camera(Scene.time(state, rules, blend), state, rules, height, side)
	camera.fov = shot.fov
	camera.position = shot.from
	camera.look_at(shot.to)
