# What the Final Stroke shows: the slow half second, which loses no press, the
# input with each player's own button names, the ring and dimming, and what is
# left on screen once it is over. Stand-ins: models only take longer.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Noto := preload("res://view/model/noto.gd")
const Game := preload("res://tests/final_game.gd")
const Events := preload("res://tests/input_events.gd")
const MatchView := preload("res://view/match_view.gd")
const FinalPrompt := preload("res://ui/final_prompt.gd")
const Daze := preload("res://view/final/daze.gd")
const After := preload("res://view/final/after.gd")
const Labels := preload("res://input/labels.gd")
const InputWord := preload("res://sim/input_word.gd")
const Match := preload("res://sim/match.gd")


func run(t: Check) -> void:
	var models: bool = MatchView.models
	MatchView.models = false
	var g := Game.new()
	await _half_speed(t, g)
	await _tap(t, g)
	await _prompt(t, g)
	await _pads(t, g)
	await _computer(t, g)
	await _struck(t, g)
	await _skipped(t, g)
	await _let_pass(t, g)
	await _slack(t, g)
	await _calm_white(t, g)
	MatchView.models = true
	await _sheathed(t, g)
	g.end()
	MatchView.models = models


# The staff fighter's own stagger holds his free hand high.
func _slack(t: Check, g: Game) -> void:
	var chosen: Array = g.front.fighters.chosen.duplicate()
	g.front.fighters.chosen.assign(["itsuki", "shihou"])
	g.begin()
	g.offer()
	g.frames(60)
	var hand: float = g.game.view.body(1)._off_hand.y
	var height: float = float(g.game.session.rules.fighters[1].height) / 10000.0
	t.ok(hand < height * 0.5, "dazed, his free hand hangs: %.2f of %.2f" % [hand, height])
	g.stroke(0)
	g.frames(40)
	hand = g.game.view.body(1)._off_hand.y
	t.ok(int(g.state().scene_left) > 0 and hand < height * 0.5, "and in the scene: %.2f" % hand)
	await g.leave()
	g.front.fighters.chosen.assign(chosen)


# The torn edges are wide and bright against the ink.
func _calm_white(t: Check, g: Game) -> void:
	var whites: Array[float] = []
	for reduced: bool in [false, true]:
		g.begin()
		g.game.effects.effects.set_reduced_flash(reduced)
		g.offer()
		g.frames(2)
		whites.append(float(g.game.view.final._material.get_shader_parameter("white")))
		g.game.effects.effects.set_reduced_flash(false)
		await g.leave()
	t.ok(whites[0] == 1.0 and whites[1] < 0.7, "reduced flash keeps less white: %s" % [whites])


# The second hand's thumb toward the mouth, its wrist nearly straight.
func _held(t: Check, model: Node3D, when: String) -> void:
	var rig: RefCounted = model.rig
	var rod: Vector3 = model.scabbard().basis.z
	var thumb: Vector3 = rig.turned("LeftHand") * (rig.rest("LeftThumbMetacarpal") - rig.rest("LeftHand"))
	var fingers: Vector3 = rig.turned("LeftHand") * (rig.rest("LeftMiddleProximal") - rig.rest("LeftHand"))
	var bent: float = rad_to_deg(fingers.angle_to(rig.at("LeftHand") - rig.at("LeftLowerArm")))
	t.ok(thumb.dot(rod) > 0.0, "%s: the thumb is on the mouth's side" % when)
	t.ok(bent <= 30.0, "%s: the wrist is nearly straight (%.0f degrees)" % [when, bent])
	t.ok(rig.at("WeaponL").distance_to(model.scabbard().origin) < 0.12, "%s: the hand is at the mouth" % when)


# With the finished models, where their art is present.
func _sheathed(t: Check, g: Game) -> void:
	g.begin()
	g.frames()
	var model: Node3D = g.game.view._models[0]
	if model != null:
		model.sheathe()
		var sheath: Transform3D = model.scabbard()
		var end := Vector3(0, 0, model.weapon.mesh.get_aabb().position.z)
		var tip: Vector3 = sheath.affine_inverse() * model.weapon.transform * end
		var box: AABB = model._sheath.mesh.get_aabb()
		t.ok(tip.z >= box.position.z and tip.z <= box.end.z,
				"no blade out of either end of the scabbard: %.3f in %s" % [tip.z, box])
		t.ok(box.grow(0.01).has_point(tip), "nor out of its side: %s" % tip)
		t.ok(model.weapon.transform.origin.distance_to(sheath * Vector3(0, 0, Noto.HOME)) < 0.001,
				"the hilt at its mouth")
		_held(t, model, "at ease")
		# Sliding home: the point never leaves the scabbard once it is in.
		for tick: int in range(16, 54, 6):
			g.frames(1)
			model.sheathe(float(tick), 54.0)
			sheath = model.scabbard()
			tip = sheath.affine_inverse() * model.weapon.transform * end
			t.ok(tip.z <= Noto.MOUTH + 0.01 and box.grow(0.01).has_point(tip),
					"tick %d: the blade runs inside the scabbard: %s" % [tick, tip])
			_held(t, model, "tick %d" % tick)
	await g.leave()


func _half_speed(t: Check, g: Game) -> void:
	g.begin()
	g.offer()
	var from: int = g.state().tick
	g.frames(30)
	t.equal(int(g.state().tick) - from, 15, "half a second at half speed: a tick to two frames")
	from = g.state().tick
	g.frames(30)
	t.equal(int(g.state().tick) - from, 30, "then full speed again")
	await g.leave()
	g.begin()
	g.offer()
	g.frames(4)
	g.game.restart(Match.opening_state(g.game.session.rules))
	from = g.state().tick
	g.frames(10)
	t.equal(int(g.state().tick) - from, 10, "a restart in the slow half second ends it")
	await g.leave()
	# Each slow frame is drawn half a tick further on than the one before.
	g.begin()
	g.offer()
	var drawn: Array[float] = []
	for i: int in 4:
		g.game._physics_process(0.0)
		drawn.append(float(g.state().tick) - 1.0 + g.game._blend())
	t.ok(range(3).all(func(i: int) -> bool: return is_equal_approx(drawn[i + 1] - drawn[i], 0.5)),
			"drawn smoothly: %s" % [drawn])
	await g.leave()


# A key down and up again between two ticks of the slow half second is still read.
func _tap(t: Check, g: Game) -> void:
	g.begin("two", false)
	var hub: Object = g.game.hub_node.hub
	hub.joining = true
	for key: int in [KEY_J, KEY_KP_1]:
		hub.handle(Events.key(key, true))
		hub.handle(Events.key(key, false))
	hub.joining = false
	g.frames(100)
	g.offer()
	for i: int in 3:
		g.frames()
		if not g.game._slow_skipped:
			break
	g.frames(2)
	var tick: int = g.state().tick
	hub.handle(Events.key(KEY_Y, true))
	hub.handle(Events.key(KEY_Y, false))
	g.frames()
	t.equal([g.game._slow_skipped, int(g.state().tick)], [true, tick], "tapped in a frame with no tick")
	g.frames()
	t.ok(int(g.state().last_inputs[0]) & InputWord.ENERGY != 0, "and the next tick has the press")
	await g.leave()


func _prompt(t: Check, g: Game) -> void:
	for winner: int in 2:
		g.begin()
		var hub: Object = g.game.hub_node.hub
		hub.router.leave_all()
		hub.joining = true
		for key: int in [KEY_J, KEY_KP_1]:
			hub.handle(Events.key(key, true))
			hub.handle(Events.key(key, false))
		hub.joining = false
		g.offer(winner)
		g.frames(5)
		g.game._process(0.0)
		var prompt: FinalPrompt = g.game.prompt
		t.ok(prompt.visible, "player %d is shown the input" % (winner + 1))
		t.equal(prompt.input_text(), ["Down then → + [Y]", "Down then ← + [Num 6]"][winner],
				"with their own keys, the arrow toward the other")
		var box: Control = prompt.get_child(0)
		var width: float = box.get_viewport_rect().size.x
		t.ok((box.position.x < width * 0.25) if winner == 0 else (box.position.x > width * 0.5),
				"on their own side, %s" % box.position.x)
		t.equal(g.game.hud.get("_help").text, "", "in the help line's place")
		t.ok(g.game.view.final.ring.visible, "with the ring")
		t.ok(g.game.view.final.shown("dim") > 0.0, "and the dimming")
		t.ok(not prompt.down_lit(), "Down not yet lit")
		var before: float = prompt.bar_width()
		g.frames(60)
		g.game._process(0.0)
		t.ok(prompt.bar_width() < before, "the bar drains")
		# Down counts on the thirtieth tick after it was last held, and no later.
		var limit: int = g.game.session.rules.combat.final_down_ticks
		for late: int in [limit, limit + 1]:
			g.state().fighters[winner].down_at = int(g.state().tick) + 1 - late
			g.game._process(0.0)
			t.equal(prompt.down_lit(), late <= limit, "Down lit %d ticks on" % late)
		await g.leave()


func _pads(t: Check, g: Game) -> void:
	for winner: int in 2:
		g.begin()
		var hub: Object = g.game.hub_node.hub
		hub.router.leave_all()
		hub.joining = true
		for device: int in 2:
			hub.handle(Events.button(JOY_BUTTON_A, true, device))
			hub.handle(Events.button(JOY_BUTTON_A, false, device))
		hub.joining = false
		g.offer(winner)
		g.frames(2)
		g.game._process(0.0)
		var binding: Array = hub.profiles[winner].layouts.pad.energy[0]
		var name: String = Labels.binding(binding,
				Labels.style_for(Input.get_joy_name(winner)))
		# Whatever is plugged in here gives its own name to the button.
		t.equal([Labels.binding(binding, Labels.style_for("")), g.game.prompt.input_text()],
				["RB", "Down then %s + [%s]" % [["→", "←"][winner], name]],
				"player %d on a controller" % (winner + 1))
		await g.leave()


func _computer(t: Check, g: Game) -> void:
	for winner: int in 2:
		g.begin("computer")
		g.offer(winner)
		g.frames(5)
		g.game._process(0.0)
		var seen: Array = [g.game.prompt.visible, g.game.view.final.ring.visible]
		t.equal(seen, [winner == 0, winner == 0],
				"the computer %s: input and ring" % ["loses", "wins"][winner])
		t.ok(g.game.view.final.shown("dim") > 0.0, "the dimming either way")
		await g.leave()


# Ticks until the scene is over, one draw to a tick.
func _through(g: Game) -> void:
	for i: int in 500:
		if int(g.state().scene_left) == 0:
			return
		g.frames()


func _struck(t: Check, g: Game) -> void:
	for winner: int in 2:
		g.begin()
		g.offer(winner)
		g.stroke(winner)
		t.ok(int(g.state().scene_left) > 0, "the stroke is made")
		g.game._process(0.0)
		t.ok(not g.game.prompt.visible and not g.game.hud.visible, "nothing lies over the scene")
		_through(g)
		g.frames()
		var final: Node3D = g.game.view.final
		t.equal([final.after.became, final.after.winner], [After.STRUCK, winner], "remembered")
		t.ok(final.after.at_ease(winner) and not final.after.at_ease(1 - winner), "he stands at ease")
		var loser: Dictionary = g.state().fighters[1 - winner]
		t.equal([loser.action, final.after.shown(loser, 1 - winner).action], ["fall", "lie"],
				"the other already lies")
		t.equal(g.game.hud.banner_text(), "Player %d wins the match" % (winner + 1),
				"the match is named, not the round")
		g.frames(200)
		t.equal(g.state().phase, "over", "the match closes")
		t.ok(final.after.at_ease(winner), "still at ease")
		g.words[winner] = InputWord.JUMP
		g.frames(2)
		t.equal([final.after.became, final.after.at_ease(winner)], ["", false],
				"forgotten by the next match")
		await g.leave()


# A skip closes in ink over a quarter of a second, then clears.
func _skipped(t: Check, g: Game) -> void:
	g.begin()
	g.offer()
	g.stroke()
	g.frames(70)
	var final: Node3D = g.game.view.final
	var last: float = final.shown("cover")
	g.words[0] = InputWord.JUMP
	g.frames()
	t.equal(int(g.state().scene_left), 0, "skipped")
	var covers: Array[float] = []
	var greatest: float = 0.0
	for i: int in 45:
		covers.append(final.shown("cover"))
		greatest = maxf(greatest, absf(covers[-1] - last))
		last = covers[-1]
		g.frames()
	t.ok(covers[0] < 0.1, "the picture is not gone at once (%.2f)" % covers[0])
	t.ok(is_equal_approx(covers.max(), 1.0) and covers.find(covers.max()) in [14, 15],
			"ink a quarter of a second on (tick %d)" % covers.find(covers.max()))
	t.equal(covers[-1], 0.0, "and then clear")
	t.ok(greatest <= 0.11, "no jump on the way: %.2f" % greatest)
	await g.leave()


func _let_pass(t: Check, g: Game) -> void:
	g.begin()
	g.offer()
	g.frames(20)
	for i: int in 300:
		if g.state().phase != "finish":
			break
		g.frames()
	var final: Node3D = g.game.view.final
	t.equal(final.after.became, After.FELL, "let pass")
	t.ok(final.ring.visible and final.shown("dim") > 0.0, "ring and dimming do not snap off")
	g.frames(int(Daze.LANDS) + 10)
	t.ok(not final.ring.visible and is_zero_approx(final.shown("dim")), "they have faded")
	var loser: Dictionary = g.state().fighters[1]
	t.equal([loser.action, final.after.shown(loser, 1).action], ["lie", "dazed"],
			"no fall on the back is drawn")
	var trunk: Array[Vector3] = g.game.view.body(1).call("trunk_points")
	t.ok(trunk[2].y < 0.5, "the head is down by the floor: %.2f" % trunk[2].y)
	t.equal(g.game.hud.banner_text(), "Player 1 wins the match", "and the match is named")
	await g.leave()
