# What shows as the loading cover goes: a clean floor, and the bars and round
# text of the match about to start.
extends RefCounted


func run(t: RefCounted) -> void:
	var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	# Loading draws one of everything, this dust among them.
	scene.stage.puff(Vector3.ZERO, 0.3, 1.0)
	t.ok(not scene.stage.marks.rolling.is_empty(), "dust left over from loading")
	scene._uncovered()
	t.ok(scene.stage.marks.rolling.is_empty(), "and none of it once the cover goes")
	t.equal(scene.hud._clock.text, str(ceili(float(scene.session.state.clock) / 60.0)),
			"the round's clock is there before the first tick")
	t.ok(scene.hud._banner.text != "", "and its text: %s" % scene.hud._banner.text)
	scene.free()
