# Shihou has no Energy, no Ultimate, no Lessons and no sword. In every mode his
# Energy and Ultimate buttons do nothing and nothing of Itsuki's is offered or
# drawn on him, while Itsuki's own still work against him.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Front := preload("res://modes/front.gd")
const MatchMode := preload("res://modes/match_mode.gd")
const MatchView := preload("res://view/match_view.gd")
const Art := preload("res://view/model/art.gd")
const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")
const Energy := preload("res://sim/energy.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Bodies := preload("res://view/bodies.gd")
const Scene := preload("res://view/energy/ultimate_scene.gd")

const PAIRS: Array = [["shihou", "itsuki"], ["itsuki", "shihou"], ["shihou", "shihou"]]
const HELD: Array[int] = [0, InputWord.LEFT, InputWord.RIGHT, InputWord.UP, InputWord.DOWN]


func run(t: Check) -> void:
	var models: bool = MatchView.models
	for pair: Array in PAIRS:
		for mode: String in ["two", "computer", "practice"]:
			# Models take long to pose: one mode has one beside a stand-in.
			MatchView.models = mode == "two" and not Art.manifest("itsuki").is_empty()
			await _buttons(t, pair, mode)
	await _lesson(t)
	MatchView.models = models
	_no_sword_recovery(t)
	_no_way_to_a_guard(t)
	_struck_by_a_scene(t)


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func _front(pair: Array) -> Front:
	var front := Front.new()
	_tree().root.add_child(front)
	front.fighters.chosen.assign(pair)
	return front


static func _done(front: Front) -> void:
	_tree().root.remove_child(front)
	front.queue_free()
	await _tree().process_frame


# Every press of the two buttons, on the ground with each direction and in a jump.
func _buttons(t: Check, pair: Array, mode: String) -> void:
	var front := _front(pair)
	front.start(mode, "hard")
	var game: MatchMode = front.running
	game.set_physics_process(false)
	var where: String = "%s against %s, %s" % [pair[0], pair[1], mode]
	for i: int in 2:
		t.equal(game.hud.energy_bar_shown(i), pair[i] == "itsuki",
				"%s: side %d has an Energy bar only with a use for it" % [where, i])
	game.session.rules.combat.endless = 1
	var half: int = 6000
	var did: Dictionary = {}
	var seen: Array = [0, 0]
	var scenes: int = 0
	var word: Array[int] = [0]
	game.input_source = func(_player: int) -> int: return word[0]
	for button: int in [InputWord.ENERGY, InputWord.ULTIMATE]:
		for held: int in HELD + [InputWord.JUMP]:
			# Each press meets two who are standing free.
			var state: Dictionary = Match.new_state(game.session.rules)
			state.phase = "fight"
			for i: int in 2:
				state.fighters[i].x = half if i == 1 else -half
				state.fighters[i].z = 0
				state.fighters[i].energy = Energy.full(game.session.rules.combat)
			game.restart(state)
			for tick: int in 420:
				# In a jump the button follows the leap; held directions stay on.
				word[0] = 0
				if held == InputWord.JUMP:
					word[0] = InputWord.JUMP if tick < 2 else (button if tick in [12, 13] else 0)
				elif tick < 2:
					word[0] = held | button
				game.step(game._words())
				if tick % 6 == 0:
					game._process(0.05)
				state = game.session.state
				scenes += int(int(state.scene_left) > 0)
				for i: int in 2:
					var fighter: Dictionary = state.fighters[i]
					if pair[i] == "itsuki":
						if fighter.attack != "":
							did[fighter.attack] = true
						continue
					var moves: Dictionary = game.session.rules.fighters[i].moves
					var energy: bool = fighter.attack != "" and (int(moves[fighter.attack].energy) != 0
							or int(moves[fighter.attack].ultimate) != 0)
					# Only his own presses count: the computer may strike as it likes.
					if (energy or int(state.scene_by[i]) != 0
							or state.projectiles.any(func(shot: Dictionary) -> bool: return int(shot.who) == i)
							or (fighter.attack != "" and (i == 0 or mode == "two"))):
						seen[i] += 1
				# Done when what was pressed for is over; the computer goes on.
				if tick > 40 and int(state.scene_left) == 0 and state.projectiles.is_empty() \
						and state.fighters[0].attack == "" \
						and (mode != "two" or state.fighters[1].attack == ""):
					break
	t.equal(seen, [0, 0], "%s: Shihou's Energy and Ultimate buttons do nothing" % where)
	# Itsuki on a side that is pressed for still has both.
	if pair[0] == "itsuki" or (pair[1] == "itsuki" and mode == "two"):
		var moves: Dictionary = game.session.rules.fighters[pair.find("itsuki")].moves
		t.ok(did.keys().any(func(name: String) -> bool: return int(moves[name].ultimate) != 0)
				and did.keys().any(func(name: String) -> bool: return int(moves[name].energy) != 0),
				"%s: Itsuki's still work, got %s" % [where, did.keys()])
	# Against the computer it may be blocked.
	if pair.has("itsuki") and (pair[0] == "itsuki" and mode != "computer" or mode == "two"):
		t.ok(scenes > 0, "%s: Itsuki's Ultimate lands on Shihou and its scene is played" % where)
	await _done(front)


func _lesson(t: Check) -> void:
	var front := _front(["shihou", "shihou"])
	front.start("lesson", "movement")
	var names: Array = front.running.session.rules.fighters.map(
			func(fighter: Dictionary) -> String: return fighter.name)
	t.equal(names, ["Itsuki", "Itsuki"], "a Lesson is played with Itsuki whoever was picked")
	await _done(front)


# The poses the sword is eased out of: each drawn after what came before is as if
# drawn with nothing before it.
func _no_sword_recovery(t: Check) -> void:
	var names: Array[String] = ["shihou", "itsuki"]
	var rules: Dictionary = Loader.load_rules(names).rules
	var fighter: Dictionary = Match.new_state(rules).fighters[0]
	var combat: Dictionary = rules.combat
	var drop: int = int(combat.deflect_last) + int(combat.deflect_rest)
	var throws: int = int(combat.throw_start) + int(combat.throw_live) - 1 + int(combat.throw_rest)
	var long: Dictionary = {"stagger": 24, "deflect": drop, "throw": throws,
			"toss": combat.throw_recover_ticks, "rise": combat.rise_ticks,
			"broke": combat.throw_broke_ticks, "land": 6, "idle": 12}
	for order: Array in [["stagger", "idle"], ["deflect", "idle"], ["throw", "idle"],
			["toss", "idle"], ["idle", "rise"], ["holding", "broke"], ["air", "land"]]:
		var used: Node3D = Bodies.make("Shihou", 1.55, 0)
		var off: int = 0
		for action: String in order:
			fighter.action = action
			fighter.stun = long.get(action, 20)
			fighter.word = InputWord.GUARD
			for tick: int in int(long.get(action, 12)) + 1:
				fighter.action_tick = tick
				var fresh: Node3D = Bodies.make("Shihou", 1.55, 0)
				for body: Node3D in [used, fresh]:
					body.call("pose", fighter, rules, float(tick), 0.0)
				off += int(not _same(_hands(used), _hands(fresh)))
				fresh.free()
		t.equal(off, 0, "his %s then %s are drawn with no sword's way between" % order)
		used.free()


# The last ticks of these bring a sword back toward what is held. He is drawn the
# same whatever is held.
func _no_way_to_a_guard(t: Check) -> void:
	var names: Array[String] = ["shihou", "itsuki"]
	var rules: Dictionary = Loader.load_rules(names).rules
	var fighter: Dictionary = Match.new_state(rules).fighters[0]
	var combat: Dictionary = rules.combat
	var ends: Dictionary = {"stagger": 24,
			"deflect": int(combat.deflect_last) + int(combat.deflect_rest),
			"throw": int(combat.throw_start) + int(combat.throw_live) - 1 + int(combat.throw_rest),
			"toss": combat.throw_recover_ticks}
	for action: String in ends:
		var bodies: Array[Node3D] = [Bodies.make("Shihou", 1.55, 0), Bodies.make("Shihou", 1.55, 0),
				Bodies.make("Shihou", 1.55, 0)]
		var off: int = 0
		fighter.action = action
		fighter.stun = ends[action]
		for tick: int in range(int(ends[action]) - 8, int(ends[action]) + 1):
			fighter.action_tick = tick
			var drawn: Array = []
			for i: int in 3:
				fighter.word = 0 if i == 0 else InputWord.GUARD
				fighter.held = Intent.DOWN if i == 2 else 0
				bodies[i].call("pose", fighter, rules, float(tick), 0.0)
				drawn.append(_hands(bodies[i]))
			off += int(not _same(drawn[0], drawn[1])) + int(not _same(drawn[0], drawn[2]))
		t.equal(off, 0, "his %s ends the same with a guard held, high or low" % action)
		for body: Node3D in bodies:
			body.free()


static func _hands(body: Node3D) -> Array:
	var joints: Dictionary = body.call("joints")
	return [joints.hips, joints.sword, joints.off_hand, joints.staff, joints.ankles]


# Alike to a millimeter: the last bits of a number tell nothing.
static func _same(first: Variant, second: Variant) -> bool:
	if first is Array:
		for i: int in (first as Array).size():
			if not _same(first[i], second[i]):
				return false
		return true
	if first is Transform3D:
		var a: Transform3D = first
		var b: Transform3D = second
		return _same([a.origin, a.basis.x, a.basis.y, a.basis.z],
				[b.origin, b.basis.x, b.basis.y, b.basis.z])
	return (first as Vector3).distance_to(second) < 0.001


func _struck_by_a_scene(t: Check) -> void:
	var names: Array[String] = ["itsuki", "shihou"]
	var rules: Dictionary = Loader.load_rules(names).rules
	var fighter: Dictionary = Match.new_state(rules).fighters[1]
	var body: Node3D = Bodies.make("Shihou", 1.55, 1)
	fighter.action = "stagger"
	body.call("pose", fighter, rules, 8.0, 0.0)
	var own: Array = _hands(body)
	fighter.action = "idle"
	var hips: Array[float] = []
	for tick: int in [0, Scene.CLICK + 30]:
		body.call("pose", fighter, rules, 0.0, 0.0,
				{"over": Scene._struck(float(tick), rules, 1.55)})
		var struck: Array = _hands(body)
		hips.append((struck[0] as Transform3D).origin.y)
		for part: int in [1, 3]:
			t.ok(_same(struck[part], own[part]), "struck at %d, the %s is as his own stagger has it" % [
					tick, "palm on the staff" if part == 1 else "staff"])
	t.ok(hips[1] < hips[0] - 0.01, "and his legs give when the cuts open: %s" % [hips])
	body.free()
