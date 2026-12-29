# Which fall is a crumple, when its parts land and how its poses mirror, told
# from made-up states. No art is needed.
extends RefCounted

const Check := preload("res://tests/check.gd")
const FallRecord := preload("res://view/fall_record.gd")
const Landings := preload("res://view/crumple_landings.gd")
const Keys := preload("res://view/model/crumple_keys.gd")
const Loader := preload("res://data/loader.gd")
const Fx := preload("res://sim/fx.gd")


func run(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	t.ok(Keys.FALL == int(rules.combat.fall_ticks) and Keys.RISE == int(rules.combat.rise_ticks),
			"the poses run as long as the rules' fall and rise")
	_records(t)
	_landings(t)
	_mirror(t)


# The second fighter's state so many ticks in, doing this.
static func _state(tick: int, action: String, age: int, extra: Dictionary = {}) -> Dictionary:
	var fighter: Dictionary = {"action": action, "action_tick": age, "health": 100, "y": 0,
			"off_perch": 0, "rise": 0, "facing": Fx.HALF_TURN}
	fighter.merge(extra, true)
	var other: Dictionary = fighter.duplicate()
	other.action = "idle"
	return {"tick": tick, "view": 0, "freeze": 0, "fighters": [other, fighter]}


# A strike's knockdown: a freeze on its first tick, the fall, then lying.
static func _struck(health: int = 100) -> Array[Dictionary]:
	var states: Array[Dictionary] = [_state(9, "idle", 1)]
	for i: int in 3:
		states.append(_state(10 + i, "fall", 0, {"health": health}))
		states.back().freeze = 2 - i
	for age: int in range(1, 21):
		states.append(_state(12 + age, "fall", age, {"health": health}))
	for age: int in 30:
		states.append(_state(33 + age, "lie", age if health > 0 else mini(age, 1),
				{"health": health}))
	return states


static func _told(states: Array, record: FallRecord = FallRecord.new()) -> Dictionary:
	for state: Dictionary in states:
		record.observe(state)
	return record.of(1)


func _records(t: Check) -> void:
	var states: Array[Dictionary] = _struck()
	var last: Dictionary = _told(states)
	t.ok(last.has("left") and last.lie == 33, "a struck fighter lies in a crumple: %s" % last)
	# Facing left with the camera in front, his right is on the far side.
	t.ok(last.get("left") == false, "he tips over the hip away from the camera")
	t.ok(_told([_state(9, "idle", 1), _state(10, "fall", 0, {"facing": 0})]).get("left") == true,
			"over the other hip when he faces the other way")
	var record := FallRecord.new()
	_told(states, record)
	_told(states.slice(8, 20), record)
	t.ok(_told(states.slice(20), record) == last, "rewound and played again, the same")
	t.ok(_told(states.slice(40)) == {"left": false, "lie": 33, "rolled": false},
			"never seen to fall, a lying fighter still lies as struck")
	t.ok(not _told([_state(9, "held", 5), _state(10, "fall", 1), _state(11, "fall", 2)]).has("left"),
			"a throw's fall is no crumple, nor a scene's")
	t.ok(not _told([_state(9, "launched", 30, {"rise": -5}),
			_state(10, "lie", 0, {"rise": -5})]).has("left"), "nor is a launch's landing")
	t.ok(not _told([_state(9, "idle", 1), _state(10, "fall", 0, {"y": 500})]).has("left"),
			"nor a hit off the floor")
	t.ok(not _told([_state(40, "lie", 7, {"rise": -5})]).has("left"),
			"never seen, one still falling from a launch is no crumple")
	var up: Array = states.duplicate()
	up.append(_state(63, "roll", 1))
	up.append(_state(64, "rise", 1))
	var risen: Dictionary = _told(up)
	t.ok(risen.get("rolled") == true and risen.get("left") == false,
			"rolling and rising keep the hip: %s" % risen)


func _landings(t: Check) -> void:
	for health: int in [100, 0]:
		var states: Array[Dictionary] = _struck(health)
		var landings := Landings.new()
		landings.crumples = [false, true]
		var first: Array = _heard(landings, states)
		t.ok(first == [["knee", 23], ["hip", 26], ["shoulder", 36]],
				"health %d: knee, hip and shoulder once each: %s" % [health, first])
		var again: Array = _heard(landings, states.slice(10))
		t.ok(again == first, "health %d: after a rewind, again at the same ticks: %s" % [health, again])
	var plain := Landings.new()
	t.ok(_heard(plain, _struck()).is_empty(), "without the art nothing lands early")


static func _heard(landings: Landings, states: Array) -> Array:
	var heard: Array = []
	for state: Dictionary in states:
		landings.observe(state)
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
