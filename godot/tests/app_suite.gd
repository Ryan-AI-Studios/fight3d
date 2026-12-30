# The playable scene, its HUD and camera, and leaving the controls screen.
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


func _hud(t: Check) -> void:
	var hud := Hud.new()
	hud.build([1000, 1000], ["A", "B"], [Color.BLUE, Color.RED])
	var state: Dictionary = Strike.new().k.state
	state.fighters[1].health = 500
	state.fighters[1].combo_hits = 3
	state.fighters[1].combo_damage = 150
	hud.update(state)
	t.ok(is_equal_approx(hud.health_width(1), Hud.WIDTH * 0.5) and is_equal_approx(
			hud.health_width(0), Hud.WIDTH), "the bars follow health")
	# What is left sits beside the clock: player 1's bar ends there, player 2's starts there.
	state.fighters[0].health = 250
	hud.update(state)
	t.ok(is_equal_approx(hud.health_left(0), Hud.EDGE + Hud.WIDTH * 0.75),
			"player 1 is damaged from the outer edge inward")
	t.ok(is_equal_approx(hud.health_left(1), -Hud.EDGE - Hud.WIDTH), "and so is player 2")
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
			watch.observe(s.k.events.slice(before), s.k.state, s.k.rules)
		t.equal(watch.text, case[1], "the advantage shown after an exchange")
	_first_free_tick(t)
	var watch := Advantage.new()
	var idle: Dictionary = Strike.new().k.state
	watch.observe([{"kind": "hit", "move": "First Wind"}], idle, Strike.new().k.rules)
	t.equal(watch._free, [-1, -1] as Array[int], "no one is free on the tick of a hit")
	watch.observe([{"kind": "hit", "move": "First Wind"}, {"kind": "block", "move": "Heel"}], idle,
			Strike.new().k.rules)
	t.equal(watch._what, "First Wind hit and Heel blocked", "two contacts on a tick are both named")


# An attack begun on the first free tick still counts from that tick, and a
# follow-up cut short of its parent's end does not count as being free.
func _first_free_tick(t: Check) -> void:
	var s := Strike.new()
	var watch := Advantage.new()
	s.begin("First Wind", 15000, Strike.Kit.G)
	s.contact(s.k.state.tick, Strike.Kit.G)
	watch.observe(s.k.events, s.k.state, s.k.rules)
	var begun: bool = false
	for i: int in 60:
		var before: int = s.k.events.size()
		# The blocker taps the whole time, so the buffer has it on the first tick.
		s.k.hold(0, Strike.Kit.G if begun else Strike.Kit.G | (Strike.H if i % 2 == 0 else 0))
		begun = begun or s.k.fighter(1).attack != ""
		if begun:
			s.apart(80000)
		watch.observe(s.k.events.slice(before), s.k.state, s.k.rules)
	t.ok(begun, "the blocker's buffered cut came out")
	t.equal(watch.text, "First Wind blocked: player 1 -4, player 2 +4",
			"a buffered attack does not hide the first free tick")
	s = Strike.new()
	watch = Advantage.new()
	s.begin("First Wind", 15000)
	s.contact(s.k.state.tick)
	watch.observe(s.k.events, s.k.state, s.k.rules)
	s.apart(80000)
	var follow: Dictionary = s.moves[s.moves["First Wind"].follow[0]]
	var queued: bool = false
	var cancelled: int = -1
	for i: int in 90:
		var before: int = s.k.events.size()
		s.k.hold(Strike.H if not queued and i % 2 == 1 else 0)
		queued = queued or s.k.fighter(0).queued != ""
		if cancelled < 0 and s.k.fighter(0).attack == follow.name:
			cancelled = s.k.state.tick
		watch.observe(s.k.events.slice(before), s.k.state, s.k.rules)
	t.ok(cancelled >= 0, "the follow-up came out")
	# +6 alone, less the 17 ticks the follow-up adds to the cut it interrupts.
	t.equal(watch.text, "First Wind hit: player 1 -11, player 2 +11", "a follow-up is not a free tick")


func _leaving(t: Check) -> void:
	var hub := Hub.new(Events.clean_folder("leave"))
	var screen := Screen.new()
	screen.setup(hub)
	screen.model.activate("change:horizontal")
	var prompt: String = screen.model.message
	t.ok(screen.model.capture != null, "waiting for an input")
	t.ok(hub.router.joined.is_connected(screen.model._on_joined), "listening to the hub")
	screen.model.detach()
	t.ok(screen.model.capture == null, "leaving ends the capture")
	t.ok(screen.model.message != prompt, "and takes its prompt away")
	t.ok(not hub.router.joined.is_connected(screen.model._on_joined)
			and not hub.router.device_lost.is_connected(screen.model._on_lost),
			"and stops listening")
	screen.model.attach()
	t.ok(hub.router.joined.is_connected(screen.model._on_joined), "shown again, it listens again")
	screen.model.activate("join")
	t.ok(hub.joining, "joining is on")
	screen.model.detach()
	t.ok(not hub.joining, "leaving stops joining")
	t.equal(screen.model.message, "Nothing changed.", "and its prompt")
	screen.model.attach()
	screen.model.activate("test")
	t.ok(screen.model.testing, "test mode is on")
	screen.model.detach()
	t.ok(not screen.model.testing, "and leaving ends it")
	t.equal(screen.model.message, "Nothing changed.", "as for test mode")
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
