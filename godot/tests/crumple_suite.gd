# Which fall is a crumple, when its parts land and how its poses mirror, told
# from made-up states. No art is needed.
extends RefCounted

const Check := preload("res://tests/check.gd")
const FallRecord := preload("res://view/fall_record.gd")
const Landings := preload("res://view/crumple_landings.gd")
const Keys := preload("res://view/model/crumple_keys.gd")
const Loader := preload("res://data/loader.gd")
const Reactions := preload("res://sim/reactions.gd")


func run(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	t.ok(Keys.RISE == int(rules.combat.rise_ticks), "the poses get up as long as the rules do")
	_records(t)
	_landings(t)
	_mirror(t)


# The second fighter's state: doing this, so long down, by this.
static func _state(action: String, ticks: int, cause: int = Reactions.STRIKE,
		tick: int = 0) -> Dictionary:
	var fighter: Dictionary = {"action": action, "down_by": cause, "down_left": 0,
			"down_ticks": ticks, "down_rolled": 0, "x": 0, "z": 0}
	return {"tick": tick, "freeze": 0, "scene_left": 0, "fighters": [{}, fighter]}


func _records(t: Check) -> void:
	var fighter: Dictionary = _state("lie", 30).fighters[1]
	t.equal(FallRecord.of(fighter), {"left": false, "ticks": 30, "rolled": false, "into": 0.0}, "a crumple")
	for action: String in ["fall", "roll", "rise"]:
		fighter.action = action
		t.ok(FallRecord.of(fighter).has("left"), "and in " + action)
	fighter.action = "idle"
	t.ok(FallRecord.of(fighter).is_empty(), "nothing on his feet")
	for cause: int in [Reactions.LAUNCH, Reactions.THROW, Reactions.ULTIMATE, Reactions.FINAL,
			Reactions.PERCH, Reactions.AIR]:
		t.equal(FallRecord.of(_state("lie", 30, cause).fighters[1]), {"none": true},
				"cause %d is no crumple" % cause)
	t.ok(FallRecord.of(_state("fall", 3, Reactions.BEAM).fighters[1]).has("left"), "a beam's is")


func _landings(t: Check) -> void:
	var states: Array[Dictionary] = []
	for i: int in 40:
		states.append(_state("fall" if i < 20 else "lie", i, Reactions.STRIKE, 100 + i))
	var landings := Landings.new()
	landings.crumples = [false, true]
	var first: Array = _heard(landings, states)
	t.equal(first, [["knee", 111], ["hip", 114], ["shoulder", 123]], "once each")
	t.equal(_heard(landings, states.slice(5)), first, "after a rewind, again at the same ticks")
	for key: String in ["freeze", "scene_left"]:
		# One that has heard nothing yet, stopped just short of the knee.
		var fresh := Landings.new()
		fresh.crumples = [false, true]
		_heard(fresh, states.slice(0, 11))
		var held: Dictionary = states[11].duplicate(true)
		held[key] = 3
		t.equal(fresh.part(1, held), "", "nothing lands while %s holds him" % key)
		t.equal(fresh.part(1, states[11]), "knee", "and it lands after %s" % key)
	t.ok(_heard(Landings.new(), states).is_empty(), "without the art nothing lands early")


static func _heard(landings: Landings, states: Array) -> Array:
	var heard: Array = []
	for state: Dictionary in states:
		var part: String = landings.part(1, state)
		if part != "":
			heard.append([part, state.tick])
	return heard


func _mirror(t: Check) -> void:
	var wrong: Array[String] = []
	for tick: float in [0.0, 9.0, 18.0, 24.0, 42.0]:
		var one: Dictionary = Keys.at(tick, false)
		var other: Dictionary = Keys.at(tick, true)
		if not (other.footL as Vector3).is_equal_approx((one.footR as Vector3) * Vector3(1, 1, -1)) \
				or not is_equal_approx(other.roll, -float(one.roll)):
			wrong.append("%d" % tick)
	t.ok(wrong.is_empty(), "the other hip's poses are the mirror: %s" % [wrong])
