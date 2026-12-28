# The three jumps to choose between: how high and long each is, the second jump,
# the attacks a flight allows, the camera and the key that changes version.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const JumpTrial := preload("res://modes/jump_trial.gd")
const FightCamera := preload("res://view/fight_camera.gd")
const Versus := preload("res://modes/versus.gd")
const Units := preload("res://view/units.gd")

const J: int = InputWord.JUMP
const H: int = InputWord.HORIZONTAL

var k := Kit.new()


func run(t: Check) -> void:
	var trial := JumpTrial.new(k.rules.movement)
	# [peak, ticks in the air, toward, away]
	for want: Array in [[11000, 24, 500, 400], [17000, 32, 800, 600], [22000, 38, 1000, 800]]:
		_flight(t, trial.name(), want)
		_attacks(t, trial.name())
		if int(want[0]) == 22000:
			_again(t)
			_again_after_attack(t)
			_camera(t)
		else:
			_no_second(t, trial.name())
		trial.next(k.rules.movement)
	t.equal(trial.name(), "A  as now", "the versions go round")
	_switch(t)


# Jumps and plays until landed. Returns the heights, one per airborne tick.
# presses maps an airborne tick to the word pressed on it.
func _jump(presses: Dictionary = {}, hold: int = 0) -> Array:
	k.reset()
	k.hold(J | hold)
	var heights: Array = []
	for i: int in 200:
		k.hold(hold | int(presses.get(heights.size() + 1, 0)))
		if k.fighter(0).action == "land":
			break
		if k.fighter(0).action == "air":
			heights.append(k.fighter(0).y)
	return heights


func _flight(t: Check, name: String, want: Array) -> void:
	var heights: Array = _jump()
	while not heights.is_empty() and int(heights[0]) == 0:
		heights.pop_front()
	t.equal([heights.max(), heights.size()], [want[0], want[1]], "%s: peak and air time" % name)
	t.equal([k.fighter(0).action, k.fighter(0).y], ["land", 0], "%s: it lands" % name)
	for case: Array in [[Kit.R, want[2]], [Kit.L, want[3]]]:
		k.reset()
		k.hold(J)
		k.hold(case[0], 0, int(k.rules.movement.takeoff_ticks) + 2)
		var x: int = k.fighter(0).x
		k.hold(0)
		t.equal(absi(int(k.fighter(0).x) - x), case[1], "%s: speed in the air" % name)


func _no_second(t: Check, name: String) -> void:
	var once: Array = _jump()
	t.equal(_jump({10: J}), once, "%s: a second press in the air does nothing" % name)


func _again(t: Check) -> void:
	for press: int in [6, 20, 32]:
		var heights: Array = _jump({press: J})
		var from: int = heights[press - 2]
		var top: int = heights.slice(press - 1).max()
		t.ok(absi(top - from - 12000) <= 100, "a second jump from %d rises 120 cm, %d" % [from, top - from])
		t.equal([k.fighter(0).action, k.fighter(0).y], ["land", 0], "and comes down")
		t.equal(_jump({press: J, press + 8: J}), heights, "there is no third")
	# A new direction with it.
	k.reset()
	k.hold(J)
	k.hold(Kit.R, 0, 12)
	k.hold(Kit.L | J)
	var x: int = k.fighter(0).x
	k.hold(Kit.L)
	t.equal(int(k.fighter(0).x) - x, -800, "the second jump goes where it is now pointed")
	# The next jump has its second again.
	k.hold(0, 0, 120)
	k.hold(J)
	k.hold(0, 0, 10)
	k.hold(J)
	t.equal(k.fighter(0).air_jumps, 1, "and every jump has one")


func _attacks(t: Check, name: String) -> void:
	var twice: bool = int(k.rules.movement.second_jump_peak) > 0
	k.reset()
	k.hold(J)
	k.hold(0, 0, 5)
	var begun: int = 0
	var was: int = 0
	for i: int in 120:
		# A horizontal pressed every other tick.
		var word: int = (H if i % 2 == 0 else 0) | (J if twice and i == 20 else 0)
		k.hold(word)
		var now: int = k.fighter(0).attack_tick
		begun += int(k.fighter(0).attack != "" and k.fighter(0).action == "air" and now == 1
				and was != 1)
		was = now
		if k.fighter(0).action == "land":
			break
	t.equal(begun, 2 if twice else 1, "%s: attacks in one flight" % name)


# Jump pressed during an air attack that ends in the air is not lost, on any
# tick of it: the second jump comes when the attack is over.
func _again_after_attack(t: Check) -> void:
	var total: int = k.rules.fighters[0].moves["Air Cut"].total
	for press: int in range(1, total):
		k.reset()
		k.hold(J)
		k.hold(0, 0, int(k.rules.movement.takeoff_ticks) + 2)
		k.hold(H)
		t.equal(k.fighter(0).attack, "Air Cut", "an air attack starts")
		k.hold(0, 0, press - 1)
		k.hold(J)
		k.hold(0, 0, total - press)
		t.equal(k.fighter(0).air_jumps, 1, "Jump pressed on tick %d of the attack" % (press + 1))


# The match camera holds both fighters, head and feet, at the top of two jumps.
func _camera(t: Check) -> void:
	var camera := FightCamera.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(camera)
	var top: float = float(int(k.rules.movement.jump_peak)
			+ int(k.rules.movement.second_jump_peak)) / Units.METER
	for apart: float in [0.7, 4.0, 12.0]:
		var low := Vector3(-apart * 0.5, 0.0, 0.0)
		var high := Vector3(apart * 0.5, top, 0.0)
		camera.jumps_to = top
		camera.place(low, high, 0.0, Vector2(1280.0, 720.0))
		var half: float = tan(deg_to_rad(camera.fov) * 0.5)
		for point: Vector3 in [low, high + Vector3.UP * 1.9]:
			var seen: Vector3 = camera.transform.affine_inverse() * point
			t.ok(absf(seen.y / seen.z) < half * 0.85 and absf(seen.x / seen.z) < half * 16.0 / 9.0,
					"%.1f m apart, in the picture: %s" % [apart, point])
	camera.free()


func _switch(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene := Versus.new()
	tree.root.add_child(scene)
	scene.set_physics_process(false)
	for i: int in 3:
		scene.step([0, 0])
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F2
	key.pressed = true
	scene.hub_node.hub.handle(key)
	scene._unhandled_input(key)
	scene._process(0.0)
	t.equal([scene.session.state.tick, scene.session.rules.movement.jump_peak], [0, 17000],
			"F2 changes the jump and starts the match again")
	t.ok(scene.hud._corner.text.contains("B  high") and scene.hud._corner.text.contains("1.7 m"),
			"and the corner says which, and what it is")
	t.ok(not scene.hub_node.hub.router.devices.has(scene.hub_node.hub.router.KEYBOARD),
			"and the key joins no one to the match")
	scene.free()
