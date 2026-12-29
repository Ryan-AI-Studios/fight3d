# What put a fighter down, kept in his state: each way down, the hip he tips
# over, how long he has been down, and that getting up and a new round clear it.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Final := preload("res://tests/final_kit.gd")
const Stance := preload("res://tests/stance_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const InputWord := preload("res://sim/input_word.gd")
const Fx := preload("res://sim/fx.gd")
const Tumble := preload("res://sim/tumble.gd")
const Landings := preload("res://view/crumple_landings.gd")

const FIELDS: Array[String] = ["down_by", "down_left", "down_ticks", "down_rolled"]


func run(t: Check) -> void:
	_ways(t)
	_hip(t)
	_counts(t)
	_clears(t)
	_others(t)
	_meaty(t)
	_landings_frozen(t)
	_reeling(t)
	_named(t)


# Player 1 starts a move on a player 2 standing this far off. Returns once they
# are down, or in the air.
static func _strike(k: Kit, name: String, apart: int = 14000, health: int = 1000) -> void:
	k.reset()
	k.place(0, -apart >> 1, 0)
	k.place(1, apart >> 1, 0)
	k.fighter(0).energy = 30000
	k.fighter(1).health = health
	Attacks.begin(k.fighter(0), k.fighter(1), name, true)
	for i: int in 500:
		k.hold(0)
		if int(k.fighter(1).down_by) != Reactions.NOT_DOWN and int(k.state.scene_left) == 0:
			return


static func _down(fighter: Dictionary) -> Array:
	return FIELDS.map(func(key: String) -> int: return fighter[key])


func _ways(t: Check) -> void:
	var k := Kit.new()
	for case: Array in [["Slide", 1000, Reactions.STRIKE], ["Straight Cut", 1, Reactions.STRIKE],
			["Rising Moon", 1000, Reactions.LAUNCH], ["Horizon", 1000, Reactions.BEAM],
			["Eye of the Storm", 1000, Reactions.ULTIMATE]]:
		_strike(k, case[0], 14000, case[1])
		t.equal(k.fighter(1).down_by, case[2], "down by " + case[0])
	# A blow that only staggers puts nobody down.
	_strike(k, "Straight Cut")
	t.equal(_down(k.fighter(1)), [0, 0, 0, 0], "a stagger")
	k.reset()
	k.place(1, 5000, 0)
	k.place(0, -4000, 0)
	k.hold(InputWord.THROW)
	k.hold(0, 0, 40)
	t.equal(k.fighter(1).down_by, Reactions.THROW, "a throw")
	# Struck as they jump.
	k.reset()
	k.place(0, -6000, 0)
	k.place(1, 6000, 0)
	k.hold(0, InputWord.JUMP)
	k.hold(0, 0, 3)
	Attacks.begin(k.fighter(0), k.fighter(1), "Returning Cut", true)
	for i: int in 40:
		k.hold(0)
		if k.fighter(1).action == "fall":
			break
	t.equal(k.fighter(1).down_by, Reactions.AIR, "a strike on one in the air")
	var s := Stance.new("itsuki", 1)
	s.apart(14000)
	s.climb()
	s.attack("Straight Cut")
	s.run_out(40)
	t.equal(s.me().down_by, Reactions.PERCH, "knocked off the staff")
	for winner: int in 2:
		var kit := Final.new()
		kit.setup(winner)
		kit.kill(winner, "Straight Cut")
		kit.settle(winner)
		t.equal(_down(kit.state.fighters[1 - winner]), [0, 0, 0, 0], "dazed he is still up")
		kit.run(int(kit.rules.combat.final_offer_ticks) + 2, winner)
		t.equal(kit.state.fighters[1 - winner].down_by, Reactions.FINAL,
				"the offer running out, winner %d" % winner)


# The hip is settled from the view and his facing, in whole numbers, the same
# for either player.
func _hip(t: Check) -> void:
	var quarter: int = Fx.QUARTER_TURN
	for case: Array in [[0, 1], [quarter - 1, 1], [quarter, 0], [quarter + 1, 0],
			[Fx.HALF_TURN, 0], [-quarter, 0], [-quarter + 1, 1], [-1, 1]]:
		for view: int in [0, 700, 3900]:
			var fighter: Dictionary = {"facing": (view + int(case[0])) & Fx.MASK}
			Reactions.put_down(fighter, Reactions.STRIKE, view)
			t.equal(fighter.down_left, case[1], "facing %d from screen right %d" % [case[0], view])
	var other: Dictionary = {"facing": 0}
	Reactions.put_down(other, Reactions.THROW, 0)
	t.equal(other.down_left, 0, "kept at nothing where nobody crumples")
	# Mirrored: whoever strikes, the one facing screen right tips over his left.
	var k := Kit.new()
	_strike(k, "Slide")
	t.equal(k.fighter(1).down_left, 0, "player 2, facing screen left")
	k.reset()
	k.place(0, -7000, 0)
	k.place(1, 7000, 0)
	Attacks.begin(k.fighter(1), k.fighter(0), "Slide", true)
	for i: int in 60:
		k.hold(0)
		if k.fighter(0).action == "fall":
			break
	t.equal(k.fighter(0).down_left, 1, "player 1, facing screen right")


func _counts(t: Check) -> void:
	for health: int in [1000, 1]:
		var k := Kit.new()
		_strike(k, "Slide", 14000, health)
		var told: Array[int] = []
		for i: int in 60:
			var fighter: Dictionary = k.fighter(1)
			if int(k.state.freeze) == 0 and fighter.action in ["fall", "lie"]:
				told.append(fighter.down_ticks)
			k.hold(0)
		var wrong: Array = []
		for i: int in range(1, told.size()):
			if told[i] != told[i - 1] + 1:
				wrong.append([i, told[i - 1], told[i]])
		t.ok(told.size() > 45 and wrong.is_empty(),
				"health %d: down_ticks counts every tick he falls and lies: %s" % [health, wrong])
		# A copy taken here and played on tells the same.
		var copy: Dictionary = k.state.duplicate(true)
		k.hold(0, 0, 10)
		var after: Array = _down(k.fighter(1))
		k.state = copy
		k.hold(0, 0, 10)
		t.equal(_down(k.fighter(1)), after, "health %d: restored and played on" % health)


func _clears(t: Check) -> void:
	var k := Kit.new()
	_strike(k, "Slide")
	k.hold(0, 0, 30)
	k.hold(0, InputWord.UP, 3)
	t.equal([k.fighter(1).action, k.fighter(1).down_rolled], ["roll", 1], "rolling is remembered")
	k.hold(0, 0, 40)
	t.equal([k.fighter(1).action, _down(k.fighter(1))], ["idle", [0, 0, 0, 0]], "and up again")
	# The last blow of a round, and then the next round.
	var final := Final.new()
	final.rules.combat.final_offer_ticks = 1
	final.setup(0)
	final.state.wins = [0, 0]
	final.kill(0, "Straight Cut")
	t.equal(final.state.fighters[1].down_by, Reactions.STRIKE, "beaten")
	final.run(400)
	t.equal([final.state.round, _down(final.state.fighters[1])], [2, [0, 0, 0, 0]],
			"a new round")


# Launched and struck again in the air he is still a launch's.
func _others(t: Check) -> void:
	var k := Kit.new()
	_strike(k, "Rising Moon")
	k.hold(0, 0, 30)
	k.place(0, int(k.fighter(1).x) - 9000, 0)
	var health: int = k.fighter(1).health
	Attacks.begin(k.fighter(0), k.fighter(1), "First Wind", true)
	k.hold(0, 0, 20)
	t.equal([k.fighter(1).health < health, k.fighter(1).air_hits], [true, 1], "struck in the air")
	t.equal(k.fighter(1).down_by, Reactions.LAUNCH, "an air hit after a launch")


# Struck down again on the very tick he is up: the new fall starts from nothing.
func _meaty(t: Check) -> void:
	for up: int in [InputWord.GUARD, InputWord.UP]:
		var k := Kit.new()
		_strike(k, "Slide")
		k.hold(0, 0, 30)
		for i: int in 80:
			if k.fighter(1).action == "idle":
				break
			# A blow that lands on the first tick he can be struck.
			var last: int = int(k.rules.combat.rise_ticks)
			if k.fighter(1).action == "rise" and int(k.fighter(1).action_tick) == last:
				k.place(0, int(k.fighter(1).x) - 9000, k.fighter(1).z)
				Attacks.begin(k.fighter(0), k.fighter(1), "First Wind", true)
				k.fighter(0).attack_tick = int(k.rules.fighters[0].moves["First Wind"].start) - 1
				k.fighter(1).health = 1
				k.hold(0, 0)
				break
			k.hold(0, up)
		t.equal([k.fighter(1).action, _down(k.fighter(1)).slice(2)], ["fall", [0, 0]],
				"struck as he gets up (%d): a fresh fall, no roll carried over" % up)


# A freeze on the tick something lands holds it; it is heard once, after.
func _landings_frozen(t: Check) -> void:
	for tick: int in [Landings.KNEE, Landings.HIP, Landings.SHOULDER]:
		var k := Kit.new()
		_strike(k, "Slide", 14000, 1)
		var landings := Landings.new()
		landings.crumples = [false, true]
		var heard: Array[String] = []
		var froze: int = 0
		var heard_frozen: int = 0
		for i: int in 90:
			if int(k.fighter(1).down_ticks) == tick - 1:
				k.state.freeze = 5
				k.fighter(1).down_ticks = tick
			k.hold(0)
			var part: String = landings.part(1, k.state)
			if int(k.state.freeze) > 0:
				froze += 1
				heard_frozen += int(part != "")
			if part != "":
				heard.append(part)
		t.equal(heard, ["knee", "hip", "shoulder"], "frozen on tick %d: each once" % tick)
		t.equal([froze > 0, heard_frozen], [true, 0], "and nothing while it is frozen")


# The heavy blow he reels from is told while he reels, for drawing only.
func _reeling(t: Check) -> void:
	var k := Kit.new()
	for case: Array in [["Turning Tide", "Turning Tide"], ["Straight Cut", ""]]:
		k.reset()
		k.place(0, -7000, 0)
		k.place(1, 7000, 0)
		Attacks.begin(k.fighter(0), k.fighter(1), case[0], true)
		for i: int in 60:
			k.hold(0)
			if k.fighter(1).action == Reactions.STAGGER:
				break
		t.equal([k.fighter(1).action, k.fighter(1).reeled_by], [Reactions.STAGGER, case[1]],
				"%s: what he reels from" % case[0])
		k.hold(0, 0, 90)
		t.equal([k.fighter(1).action, k.fighter(1).reeled_by], ["idle", ""], "gone once he is up")


# The turn of a blow in the air goes by its name: a renamed move would fall out.
func _named(t: Check) -> void:
	var rules: Dictionary = Kit.new(["itsuki", "shihou"]).rules
	for name: String in Tumble.UPWARD + Tumble.OVERHEAD:
		t.ok(rules.fighters[0].moves.has(name) or rules.fighters[1].moves.has(name),
				name + " is a move")
