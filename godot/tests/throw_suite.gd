# A throw drawn from tables: both bodies bend in the spine and at the joints,
# the thrower goes low and turns his hips first, they touch where one carries
# the other, no weapon goes into a body, the thrown one's back lands with the
# slam, and time gone back draws the same. The measuring needs the private art.
extends RefCounted

const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Throws := preload("res://sim/throws.gd")
const Intent := preload("res://sim/intent.gd")
const Keys := preload("res://view/model/throw_keys.gd")
const ThrowBody := preload("res://view/model/throw_body.gd")
const Measure := preload("res://tests/throw_measure.gd")

const TRUNK: Array[String] = Measure.TRUNK

## [thrower, thrown, back] of each throw.
const THROWS: Array = [["itsuki", "shihou", true], ["itsuki", "shihou", false],
		["shihou", "itsuki", true], ["shihou", "itsuki", false]]

# The name of the throw being judged, and whether it is a back throw.
var _name: String = ""
var _back_throw: bool = false


func run(t: RefCounted) -> void:
	for name: String in Keys.SETS:
		var end: float = Keys.at(Keys.SETS[name].THROWN, "turn", 44.0)
		var before: float = 0.0
		var turning: bool = true
		for count: int in 45:
			var turn: float = Keys.at(Keys.SETS[name].THROWN, "turn", count)
			turning = turning and (turn - before) * signf(end) >= -0.001
			before = turn
		t.ok(turning and is_equal_approx(end, 270.0 if name.ends_with("back") else -90.0),
				"%s: the thrown one turns one way, onto his back" % name)
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		t.skip("art", "no art with a lying pose to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for one: Array in THROWS:
		_back_throw = one[2]
		_name = "%s_%s" % [one[0], "back" if one[2] else "forward"]
		await _throw(t, [one[0], one[1]])
		# As player two, and with a back to the arena's edge: the thrower's, then
		# the thrown one's.
		for place: Array in [[1, 0], [0, -1], [0, 1]]:
			await _placed(t, [one[0], one[1]], place[0], place[1])
	MatchView.models = models


func _throw(t: RefCounted, pair: Array) -> void:
	var s: RefCounted = Lie.new()
	await s._open(pair, 0.9)
	var game: Node = s._game
	var f: Array = game.session.state.fighters
	f[0].buffers[Throws.BUTTON] = 1
	f[0].aimed[Throws.BUTTON] = Intent.AWAY if _back_throw else 0
	var standing: float = Measure.at(game, 0, "Hips").y
	Throws.try_start(f[0], f[1])
	# Per tick after the grab, by the count the tables go by.
	var seen: Dictionary = {}
	var still: float = 0.0
	var last: Array[Vector3] = []
	var jump: float = 0.0
	var kept: Array = []
	# A staff's way by count, and how far it is from the stand-in's before the
	# throw takes it and after it has let go.
	var ways: Dictionary = {}
	var off_guard: Dictionary = {}
	for i: int in 90:
		var older: Dictionary = game.session.state.duplicate(true)
		await s._tick()
		var state: Dictionary = game.session.state
		var a: Dictionary = state.fighters[0]
		var b: Dictionary = state.fighters[1]
		if not (a.action in [Throws.HOLD, Throws.TOSS] or b.action == "lie"):
			continue
		if b.action == "lie" and int(b.action_tick) > 12:
			break
		var bones: Array[Vector3] = Measure.bones(game)
		if pair[0] == "shihou" and int(state.freeze) == 0:
			var at: int = int(a.action_tick) if a.action == Throws.HOLD else (int(Keys.TOSS)
					+ int(a.action_tick) if a.action == Throws.TOSS else int(Keys.END) + int(b.action_tick))
			ways[at] = ThrowBody.way_of(game.view.model(0).get("retarget"))
			if at == 1:
				game.view.draw_between(older, state, 0.0)
				off_guard[0] = _off_guard(game)
				game.view.draw_between(older, state, 1.0)
			elif at == int(Keys.END) + 7:
				off_guard[at] = _off_guard(game)
		var frozen: bool = int(state.freeze) > 0
		if frozen and int(older.freeze) > 0:
			still = maxf(still, Measure.far(bones, last))
		var count: int = int(a.action_tick) if a.action == Throws.HOLD else (int(Keys.TOSS)
				+ int(a.action_tick) if a.action == Throws.TOSS else int(Keys.END) + int(b.action_tick))
		if frozen:
			count = int(Keys.TOSS)
		# From the last of the toss into the lie nothing jumps.
		elif count >= int(Keys.LANDS) and not last.is_empty():
			jump = maxf(jump, Measure.far(bones, last))
		last = bones
		var spine: Array[float] = []
		for k: int in range(1, TRUNK.size() - 1):
			spine.append(Measure.bend(game, 1, TRUNK[k - 1], TRUNK[k], TRUNK[k + 1]))
		var chest: Vector3 = Measure.at(game, 1, "UpperChest")
		seen[count] = {"spine": spine,
				"line": rad_to_deg((chest - Measure.at(game, 1, "Hips")).angle_to(Measure.at(game, 1, "Head") - chest)),
				"knees": [Measure.bend(game, 1, "LeftUpperLeg", "LeftLowerLeg", "LeftFoot"),
						Measure.bend(game, 1, "RightUpperLeg", "RightLowerLeg", "RightFoot")],
				"low": Measure.at(game, 0, "Hips").y,
				"hips": Measure.turned(game, 0, "LeftUpperLeg", "RightUpperLeg"),
				"chest": Measure.turned(game, 0, "LeftUpperArm", "RightUpperArm"),
				"gap": Measure.gap(game), "sword": Measure.weapon(game, 0), "staff": Measure.weapon(game, 1),
				"back": chest.y, "head": Measure.at(game, 1, "Head").y,
				"toes": maxf(Measure.at(game, 1, "LeftToes").y, Measure.at(game, 1, "RightToes").y),
				"lifted": Measure.at(game, 1, "Hips").y,
				"heads": Measure.at(game, 0, "Head").distance_to(Measure.at(game, 1, "Head")),
				"shins": Measure.shins(game) if _name.begins_with("itsuki") else INF, "pull": Measure.pull(game)}
		if a.action == Throws.TOSS and int(a.action_tick) in [6, 9] and not frozen:
			kept.append([older, state.duplicate(true), bones])
	# Time gone back: the same two states, drawn again.
	var again: float = 0.0
	for one: Array in kept:
		for pass_over: int in 2:
			game.view.observe(one[1])
			game.view.draw_between(one[0], one[1], 1.0)
		again = maxf(again, Measure.far(Measure.bones(game), one[2]))
	await s._close()
	# Without both ticks to draw again, nothing was shown to come back the same.
	_judge(t, seen, standing, still, jump, again if kept.size() == 2 else INF)
	_weight(t, seen)
	if pair[0] == "shihou":
		_staff(t, ways, off_guard)


# Degrees between the drawn staff and the one his stand-in holds.
static func _off_guard(game: Node) -> float:
	var held: Transform3D = game.view.get("_bodies")[0].call("joints").staff
	return rad_to_deg(ThrowBody.way_of(game.view.model(0).get("retarget")).angle_to(held.basis.x))


func _staff(t: RefCounted, ways: Dictionary, off_guard: Dictionary) -> void:
	var guarded: int = int(Keys.END) + 7
	_ok(t, off_guard.size() == 2 and off_guard[0] <= 8.0 and off_guard[guarded] <= 8.0,
			"the staff starts from his guard and ends in it: %s" % off_guard)
	var most: float = 0.0
	var turned: int = 0
	for count: int in range(2, guarded + 1):
		if ways.has(count) and ways.has(count - 1):
			turned += 1
			most = maxf(most, rad_to_deg((ways[count] as Vector3).angle_to(ways[count - 1])))
	_ok(t, turned >= 30 and most <= 60.0, "the staff turns at most %.0f degrees a tick" % most)


# Thrower by either player, from the middle or from the arena's edge: he is drawn
# without a jump and lies where the rules have him.
func _placed(t: RefCounted, pair: Array, by: int, wall: int) -> void:
	var s: RefCounted = Lie.new()
	await s._open(pair if by == 0 else [pair[1], pair[0]], 0.9)
	var game: Node = s._game
	var f: Array = game.session.state.fighters
	if wall != 0:
		# Both moved along their line until one of them is at the wall.
		var radius: int = int(game.session.rules.arena.radius) - 4000
		var lead: int = 1 - by if wall > 0 else by
		var shift: int = signi(f[1 - by].x - f[by].x) * wall * radius - int(f[lead].x)
		for i: int in 2:
			f[i].x += shift
			f[i].z = 0
	f[by].buffers[Throws.BUTTON] = 1
	f[by].aimed[Throws.BUTTON] = Intent.AWAY if _back_throw else 0
	Throws.try_start(f[by], f[1 - by])
	var last := Vector3.INF
	var jump: float = 0.0
	for i: int in 90:
		await s._tick()
		var a: Dictionary = game.session.state.fighters[by]
		var b: Dictionary = game.session.state.fighters[1 - by]
		if b.action == "lie" and int(b.action_tick) > 12:
			break
		if a.action == Throws.TOSS or b.action == "lie":
			var hips: Vector3 = Measure.at(game, 1 - by, "Hips")
			if last != Vector3.INF:
				jump = maxf(jump, hips.distance_to(last))
			last = hips
	var victim: Dictionary = game.session.state.fighters[1 - by]
	var off: float = Vector2(last.x, last.z).distance_to(Vector2(victim.x, victim.z) / 10000.0)
	var where: String = "player %d, wall %d" % [by + 1, wall]
	_ok(t, jump <= 0.3, "%s: drawn without a jump: %.2f m a tick" % [where, jump])
	# Itsuki's lying pose has his hips this far from his place, whoever threw him.
	_ok(t, off <= 0.3, "%s: he lies at his place: %.2f m off" % [where, off])
	await s._close()


func _judge(t: RefCounted, seen: Dictionary, standing: float, still: float, jump: float,
		again: float) -> void:
	_ok(t, seen.has(int(Keys.LANDS)) and seen.has(int(Keys.END) + 6), "the throw is seen through")
	var most: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var straight: int = 0
	var worst: int = 0
	var knees: float = INF
	var apart: float = 0.0
	var low: float = INF
	var gap: float = -INF
	var into: float = INF
	var sword: float = INF
	var staff: float = INF
	var counted: int = 0
	var hips_at: int = 99
	var chest_at: int = 99
	for count: int in range(1, int(Keys.LANDS) + 1):
		if not seen.has(count):
			continue
		var now: Dictionary = seen[count]
		for k: int in 4:
			most[k] = maxf(most[k], now.spine[k])
		low = minf(low, now.low)
		if absf(now.hips) > 90.0:
			hips_at = mini(hips_at, count)
		if absf(now.chest) > 90.0:
			chest_at = mini(chest_at, count)
		sword = minf(sword, now.sword)
		staff = minf(staff, now.staff)
		if count >= 4:
			counted += 1
			straight = straight + 1 if now.line < 6.0 else 0
			worst = maxi(worst, straight)
			knees = minf(knees, minf(now.knees[0], now.knees[1]))
			apart += absf(float(now.knees[0]) - float(now.knees[1]))
		# While he is carried: from the loading until he is over.
		if count >= int(Keys.TOSS) and count <= int(Keys.TOSS) + 6:
			gap = maxf(gap, now.gap)
			into = minf(into, now.gap)
	var turns: String = "%.0f %.0f %.0f %.0f" % most
	_ok(t, minf(most[0], minf(most[1], most[2])) >= 8.0, "each joint of the back bends: " + turns)
	_ok(t, worst <= 2, "no straight back for more than two ticks: %d" % worst)
	_ok(t, knees >= 15.0 and apart / counted >= 5.0,
			"knees soft and unlike: least %.0f, apart %.0f" % [knees, apart / counted])
	_ok(t, standing - low >= 0.12, "the thrower goes low: %.2f m" % (standing - low))
	_ok(t, not _back_throw or hips_at < chest_at and chest_at < 99, "hips turn before the chest: %d, %d" % [hips_at, chest_at])
	_ok(t, gap <= 0.03, "they touch while he is carried: %.2f m apart at most" % gap)
	_ok(t, into >= -0.07, "neither goes through the other: %.2f m" % into)
	_ok(t, sword >= -0.01, "the thrower's weapon stays out of him: %.2f m" % sword)
	_ok(t, staff >= -0.03, "his weapon stays out of the thrower: %.2f m" % staff)
	var early: float = seen[int(Keys.LANDS) - 2].back
	_ok(t, early >= 0.4 and float(seen[int(Keys.LANDS)].back) <= 0.3,
			"his back lands with the slam: %.2f m before it, %.2f on it"
			% [early, seen[int(Keys.LANDS)].back])
	for count: int in range(int(Keys.LANDS) - 6, int(Keys.LANDS) + 1):
		if float(seen[count].head) < 0.35:
			_ok(t, float(seen[count].head) >= float(seen[count].back) - 0.05,
					"the head does not strike first, at %d" % count)
	_ok(t, still < 0.001, "nothing moves while the blow holds: %.3f m" % still)
	_ok(t, jump <= 0.18, "no jump into lying: %.3f m a tick" % jump)
	_ok(t, again < 0.001, "drawn again after time goes back, the same: %.3f m" % again)


# The load and the drive, the two heads, the pulling hand and the way down.
func _weight(t: RefCounted, seen: Dictionary) -> void:
	var toes: float = -INF
	var heads: float = INF
	var shins: float = INF
	var pull: float = -INF
	var sword: float = INF
	var rise: float = 0.0
	var drop: float = 0.0
	for count: int in range(1, int(Keys.END) + 7):
		if not seen.has(count):
			continue
		var now: Dictionary = seen[count]
		sword = minf(sword, now.sword)
		if count <= int(Keys.TOSS):
			toes = maxf(toes, now.toes)
		if count >= 10 and count <= 15:
			heads = minf(heads, now.heads)
			shins = minf(shins, now.shins)
		if count >= 8 and count <= 18:
			pull = maxf(pull, now.pull)
		if seen.has(count - 1) and count > int(Keys.TOSS) and count <= int(Keys.END):
			rise = maxf(rise, float(now.lifted) - float(seen[count - 1].lifted))
			drop = maxf(drop, float(seen[count - 1].lifted) - float(now.lifted))
	var loaded: Dictionary = seen[int(Keys.TOSS)]
	_ok(t, toes <= 0.06, "his toes stay on the floor while he is loaded: %.2f m" % toes)
	_ok(t, loaded.low < loaded.lifted, "the thrower's hips are under his: %.2f, %.2f"
			% [loaded.low, loaded.lifted])
	_ok(t, rise <= 0.18 and drop <= 0.24, "lifted and let down over ticks: %.2f up, %.2f down"
			% [rise, drop])
	_ok(t, heads >= 0.14 and heads < INF, "the two heads pass each other: %.2f m" % heads)
	_ok(t, shins >= 0.0 and (shins < INF or not _name.begins_with("itsuki")), "the sword stays out of their shins: %.2f m" % shins)
	_ok(t, sword >= -0.01, "the thrower's weapon stays out to the end: %.2f m" % sword)
	_ok(t, _name == "shihou_forward" or pull <= 0.22 and pull > -INF, "the free hand is at the arm it pulls: %.2f m" % pull)


func _ok(t: RefCounted, passed: bool, what: String) -> void:
	t.ok(passed, "%s: %s" % [_name, what])
