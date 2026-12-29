# Who still goes down: heavy strikes only stagger, launches are lower and carry
# back, and nothing is free after a heavy stagger without a Counter Hit.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")

const HEAVY: Dictionary = {
	"itsuki": ["Falling Leaf", "Turning Tide", "Root Splitter", "Heaven Splitter", "Storm Lunge"],
	"shihou": ["Double Drop", "Shoulder Roll", "Mountain Fall", "Tumbling Swing", "Vaulting Kick",
			"Felled Tree"],
}
const LAUNCHERS: Dictionary = {"itsuki": ["Rising Moon", "Drawn Breath"],
		"shihou": ["Skyhook", "Root and Branch"]}


func run(t: Check) -> void:
	var k := Kit.new(["itsuki", "shihou"])
	_words(t, k)
	_staggers(t, k)
	_launches(t, k)


static func _moves(k: Kit, player: int) -> Dictionary:
	return k.rules.fighters[player].moves


func _words(t: Check, k: Kit) -> void:
	var fastest: int = 1000
	for player: int in 2:
		for move: Dictionary in _moves(k, player).values():
			if int(move.damage) > 0:
				fastest = mini(fastest, move.start)
	for player: int in 2:
		var name: String = ["itsuki", "shihou"][player]
		var heavy: Array = _moves(k, player).keys().filter(
				func(move: String) -> bool: return _moves(k, player)[move].on_hit == "heavy")
		var wanted: Array = HEAVY[name].duplicate()
		heavy.sort()
		wanted.sort()
		t.equal(heavy, wanted, name + "'s heavy strikes")
		for move_name: String in heavy:
			var move: Dictionary = _moves(k, player)[move_name]
			var advantage: int = int(move.hit_stun) - (int(move.live) - 1 + int(move.rest))
			t.ok(advantage == 8 and advantage < fastest, "%s: +%d, the fastest strike takes %d"
					% [move_name, advantage, fastest])


# Starts the move on the other, standing this far off, until it lands.
static func _land(k: Kit, player: int, name: String, apart: int, at: int = 0) -> void:
	k.reset()
	var side: int = 1 if player == 0 else -1
	k.place(player, at - side * (apart >> 1), 0)
	k.place(1 - player, at + side * (apart >> 1), 0)
	k.fighter(player).energy = 30000
	Attacks.begin(k.fighter(player), k.fighter(1 - player), name, true)
	for i: int in 90:
		k.hold(0)
		if int(k.fighter(1 - player).health) < 1000:
			return


func _staggers(t: Check, k: Kit) -> void:
	for player: int in 2:
		for name: String in HEAVY[["itsuki", "shihou"][player]]:
			_land(k, player, name, 12000)
			var other: Dictionary = k.fighter(1 - player)
			var from: int = other.x
			t.equal([other.action, other.down_by], [Reactions.STAGGER, 0], name + " staggers")
			k.hold(0, 0, 30)
			var pushed: int = absi(int(k.fighter(1 - player).x) - from)
			t.ok(absi(pushed - 8000) <= 100, "%s pushes 80 cm: %d" % [name, pushed])
		# The blow that ends a round still puts him down.
		var last: String = HEAVY[["itsuki", "shihou"][player]][0]
		k.reset()
		k.place(0, -6000, 0)
		k.place(1, 6000, 0)
		k.fighter(1 - player).health = 1
		Attacks.begin(k.fighter(player), k.fighter(1 - player), last, true)
		for i: int in 90:
			k.hold(0)
			if int(k.fighter(1 - player).health) == 0:
				break
		t.equal([k.fighter(1 - player).action, k.fighter(1 - player).down_by],
				[Reactions.FALL, Reactions.STRIKE], last + " ends a round with a fall")


# Top, distance back and time in the air of each launch, in the open. He goes
# back at the launch's speed until he lands, a little past its drift.
func _launches(t: Check, k: Kit) -> void:
	for player: int in 2:
		for name: String in LAUNCHERS[["itsuki", "shihou"][player]]:
			_land(k, player, name, 12000)
			var from: int = k.fighter(1 - player).x
			var top: int = 0
			var air: int = 0
			while k.fighter(1 - player).action == Reactions.LAUNCHED and air < 120:
				k.hold(0)
				top = maxi(top, k.fighter(1 - player).y)
				air += int(k.state.freeze == 0)
			var back: int = absi(int(k.fighter(1 - player).x) - from)
			var low: bool = name == "Root and Branch"
			t.ok(absi(top - (9000 if low else 12500)) <= 700, "%s: %d cm up" % [name, top / 100])
			t.ok(absi(back - (14500 if low else 12500)) <= 300, "%s: %d cm back" % [name, back / 100])
			t.ok(absi(air - 50) <= 3, "%s: %d ticks in the air" % [name, air])
			# At the wall he is stopped there.
			var limit: int = int(k.rules.arena.radius) - int(k.rules.movement.body_radius)
			var out: int = limit - 6000 if player == 0 else 6000 - limit
			_land(k, player, name, 12000, out)
			t.equal(k.fighter(1 - player).action, "launched", name + " launches at the wall")
			k.hold(0, 0, 80)
			t.ok(absi(k.fighter(1 - player).x) <= limit, name + " keeps him inside the wall")
