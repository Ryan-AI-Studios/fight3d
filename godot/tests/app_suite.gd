# The playable scene, its HUD and camera, and the controls screen over a fight.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Versus := preload("res://modes/versus.gd")
const FightCamera := preload("res://view/fight_camera.gd")
const Advantage := preload("res://view/advantage.gd")
const Hud := preload("res://ui/fight_hud.gd")
const Hub := preload("res://input/hub.gd")
const Screen := preload("res://ui/controls_screen.gd")
const Capture := preload("res://ui/capture.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const Strike := preload("res://tests/strike_kit.gd")


func run(t: Check) -> void:
	# As after a failed load: there is no view to show the debug drawing in.
	var scene := Versus.new()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F1
	key.pressed = true
	scene._unhandled_input(key)
	t.ok(scene.session == null, "F1 does nothing without a match")
	scene.open_controls()
	t.ok(scene.controls == null, "nor do the controls open")
	scene.free()
	var camera := FightCamera.new()
	for size: Vector2 in [Vector2.ZERO, Vector2(0, 720), Vector2(1280, 0)]:
		camera.place(Vector3.LEFT, Vector3.RIGHT, 0.0, size)
		t.equal(camera.position, Vector3.ZERO, "no window size, no move: %s" % size)
	camera.free()
	_hud(t)
	_advantage(t)
	_leaving(t)
	_held_stick(t)
	_readable(t)
	_pause(t)
	_keys(t)


func _hud(t: Check) -> void:
	var hud := Hud.new()
	hud.build(1000, ["A", "B"], [Color.BLUE, Color.RED])
	var state: Dictionary = Strike.new().k.state
	state.fighters[1].health = 500
	state.fighters[1].combo_hits = 3
	state.fighters[1].combo_damage = 150
	hud.update(state)
	t.ok(is_equal_approx(hud.health_width(1), Hud.WIDTH * 0.5) and is_equal_approx(
			hud.health_width(0), Hud.WIDTH), "the bars follow health")
	t.equal([hud.combo_text(0), hud.combo_text(1)], ["3 hits  150", ""], "the combo is the hitter's")
	state.fighters[1].combo_hits = 0
	for i: int in Hud.LINGER:
		hud.update(state)
	t.equal(hud.combo_text(0), "", "and goes after a while")
	hud.free()


func _advantage(t: Check) -> void:
	for case: Array in [[0, "First Wind hit: player 1 +6, player 2 -6"],
			[Strike.Kit.G, "First Wind blocked: player 1 -4, player 2 +4"]]:
		var s := Strike.new()
		var watch := Advantage.new()
		s.begin("First Wind", 15000, case[0])
		for i: int in 60:
			var before: int = s.k.events.size()
			s.k.hold(0, case[0])
			watch.observe(s.k.events.slice(before), s.k.state)
		t.equal(watch.text, case[1], "the advantage shown after an exchange")


func _leaving(t: Check) -> void:
	var hub := Hub.new(Events.clean_folder("leave"))
	var screen := Screen.new()
	screen.setup(hub)
	screen.model.activate("change:horizontal")
	t.ok(screen.model.capture != null, "waiting for an input")
	t.ok(hub.router.joined.is_connected(screen.model._on_joined), "listening to the hub")
	screen.model.detach()
	t.ok(screen.model.capture == null, "leaving ends the capture")
	t.ok(not hub.router.joined.is_connected(screen.model._on_joined)
			and not hub.router.device_lost.is_connected(screen.model._on_lost),
			"and stops listening")
	screen.model.attach()
	t.ok(hub.router.joined.is_connected(screen.model._on_joined), "shown again, it listens again")
	screen.model.activate("join")
	screen.model.detach()
	t.ok(not hub.joining, "leaving stops joining")
	screen.free()


# A stick held when a keyboard capture opens keeps sending motion.
func _held_stick(t: Check) -> void:
	var capture := Capture.new("key", {"0:ls:up": true})
	t.equal(capture.feed(Events.axis(JOY_AXIS_LEFT_Y, -1.0)), "", "a held stick is not a wrong press")
	t.equal(capture.feed(Events.axis(JOY_AXIS_LEFT_X, 1.0)), "wrong", "a new one is")


# The wind-up alone tells height and plane apart.
func _readable(t: Check) -> void:
	var moves: Dictionary = Strike.new().moves
	var poses: Dictionary = {}
	for name: String in ["First Wind", "Straight Cut", "Reed Cutter", "Crosswind", "Root Splitter"]:
		poses[name] = AttackPose.at(moves[name], float(moves[name].start) * 0.5, 1.75)
	t.ok(poses["First Wind"].hand.y > poses["Crosswind"].hand.y + 0.3
			and poses["Crosswind"].hand.y > poses["Reed Cutter"].hand.y + 0.3,
			"high, mid and low horizontals wind up at different heights")
	t.ok(poses["Straight Cut"].blade.y > 0.7 and absf(poses["First Wind"].blade.y) < 0.2,
			"a vertical is raised and a horizontal is level")
	t.ok(poses["Root Splitter"].hip < poses["Straight Cut"].hip - 0.2, "a low vertical crouches")


# The match waits behind the controls screen and goes on when it closes.
func _pause(t: Check) -> void:
	var scene := Versus.new()
	scene._ready()
	scene._physics_process(0.0)
	t.equal(scene.session.state.tick, 1, "the match runs")
	scene.open_controls()
	t.ok(scene.controls != null and not scene.hub_node.is_processing_input(),
			"the screen takes the input")
	scene._physics_process(0.0)
	t.equal(scene.session.state.tick, 1, "and the match waits")
	scene.controls.model.activate("done")
	t.ok(scene.controls == null and scene.hub_node.is_processing_input() and scene.hub_node.hub.joining,
			"Done closes it, and players may join again")
	scene._physics_process(0.0)
	t.equal(scene.session.state.tick, 2, "the match goes on")
	scene.free()


# A real key event joins a player and reaches the fight.
func _keys(t: Check) -> void:
	var scene := Versus.new()
	scene._ready()
	var press := InputEventKey.new()
	press.physical_keycode = KEY_U
	press.pressed = true
	scene.hub_node._input(press)
	scene._physics_process(0.0)
	t.equal(scene.session.state.fighters[0].attack, "First Wind",
			"player 1 joins with the keyboard and cuts")
	t.equal(scene.session.state.fighters[1].attack, "", "player 2 has not joined")
	# A button still down when the controls close does nothing until pressed anew.
	scene.open_controls()
	scene.close_controls()
	for i: int in 40:
		scene._physics_process(0.0)
	t.equal(scene.session.state.fighters[0].attack, "", "a held button is ignored after closing")
	press.pressed = false
	scene.hub_node._input(press)
	scene._physics_process(0.0)
	press.pressed = true
	scene.hub_node._input(press)
	scene._physics_process(0.0)
	t.equal(scene.session.state.fighters[0].attack, "First Wind", "until it is pressed again")
	scene.free()
