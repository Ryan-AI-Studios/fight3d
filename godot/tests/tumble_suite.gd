# The turn and the twist of a launched fighter, over made-up flights: neither
# goes faster than it may, neither jumps at a blow in the air, and a twist is out
# of him before he lands. Sim only, so it runs without the art.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Tumble := preload("res://sim/tumble.gd")


func run(t: Check) -> void:
	var blows: Array[String] = ["Millwheel", "Skyhook", "Double Drop"]
	var fastest: int = 0
	var jumped: int = 0
	var twisted: int = 0
	var short: int = 0
	for first: int in [2, 12, 24, 40]:
		for second: int in [0, 8, 20]:
			for a: String in blows:
				for b: String in blows:
					var f: Dictionary = {"action_tick": 0, "y": 0, "rise": 1300, "gravity": 52,
							"air_hits": 0, "reeled_by": "", "down_turn": Tumble.LAUNCHED_AT,
							"down_twist": 0}
					var turned: int = Tumble.LAUNCHED_AT
					var twist: int = 0
					var tick: int = 0
					while f.y > 0 or f.rise >= 0:
						var due: bool = f.air_hits == 0 and tick == first \
								or f.air_hits == 1 and second > 0 and int(f.action_tick) == second
						if due:
							f.down_turn = Tumble.at(f)
							f.down_twist = Tumble.twist(f)
							f.air_hits += 1
							f.reeled_by = a if f.air_hits == 1 else b
							f.action_tick = 0
							f.rise = 900 - 150 * f.air_hits
							f.gravity += 8
							jumped += int(Tumble.at(f) != f.down_turn or Tumble.twist(f) != f.down_twist)
						var up: int = maxi(f.rise, -f.y)
						f.y += up
						f.rise -= f.gravity
						f.action_tick += 1
						tick += 1
						var now: int = Tumble.at(f)
						var round_now: int = Tumble.twist(f)
						# The launch's own turn is a track, checked by eye; from a blow on it
						# is held to the limit.
						if f.air_hits > 0:
							fastest = maxi(fastest, maxi(absi(now - turned), absi(round_now - twist)))
						turned = now
						twist = round_now
					twisted = maxi(twisted, absi(twist))
					short += int(twist != 0)
	t.equal(jumped, 0, "a blow in the air moves neither the turn nor the twist at once")
	t.ok(fastest <= Tumble.FASTEST, "neither goes faster than %d degrees a tick: %d"
			% [Tumble.FASTEST, fastest])
	t.equal([short, twisted], [0, 0], "he lands untwisted (flights not, and the most)")
