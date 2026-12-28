# A blow is placed on the bodies of its own tick: one still waiting when a later
# tick comes keeps its own position, and a tick's events keep their order.
extends RefCounted


func run(t: RefCounted) -> void:
	var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	var effects: Node3D = scene.effects
	scene.step([0, 0])
	var state: Dictionary = scene.session.state.duplicate(true)
	var blow: Dictionary = {"id": 900001, "tick": state.tick, "kind": "hit", "who": 0, "x": 0,
			"y": 8000, "z": 0, "strength": 50, "move": "First Wind"}
	var other: Dictionary = {"id": 900002, "tick": state.tick, "kind": "swing", "who": 1, "x": 0,
			"y": 8000, "z": 0, "strength": 50, "move": "First Wind"}
	var fighter: Dictionary = state.fighters[0]
	fighter.action = "attack"
	fighter.attack = "First Wind"
	fighter.attack_tick = 14
	var before: int = effects.effects.layers.active_count()
	effects.observe([blow, other], state, scene.session.rules)
	t.equal(effects.effects.layers.active_count(), before, "nothing plays ahead of the blow before it")
	var queued: Array = effects.get("_landing")
	t.equal(queued.map(func(entry: Array) -> int: return entry[0].id), [900001, 900002],
			"both wait, in order")
	var event: Dictionary = queued[0][0]
	var own: Vector3 = event.position
	var later: Dictionary = state.duplicate(true)
	later.tick = int(later.tick) + 1
	later.fighters[0].x = int(later.fighters[0].x) + 9000
	later.fighters[0].attack_tick = 16
	effects.observe([], later, scene.session.rules)
	t.ok((effects.get("_landing") as Array).is_empty(), "the next tick plays what still waits")
	# Drawing that tick must not move it either.
	scene.view.draw_between(later, later, 0.0)
	effects.frame(0.0, false, later, scene.session.rules)
	t.equal(event.position, own, "at the blow's own position, not on newer bodies")
	t.ok(effects.effects.layers.active_count() > before, "and it shows")
	scene.free()
