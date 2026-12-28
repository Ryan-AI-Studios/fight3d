# How the computer at each level meets the staff fighter's Ultimate, pressed at
# it from within reach after a while of its own play. Not a suite.
# Run: Godot --headless --path godot --script res://tests/measure_ultimate.gd
# -- [tries] [start ticks]
extends SceneTree

const Kit := preload("res://tests/computer_kit.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Energy := preload("res://sim/energy.gd")

const MOUNTAIN: String = "Five Finger Mountain"
const LEVELS: Array[String] = ["easy", "normal", "hard"]


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var tries: int = 300 if args.is_empty() else args[0].to_int()
	for level: String in LEVELS:
		var count: Dictionary = {"struck": 0, "blocked": 0, "missed": 0, "stopped first": 0}
		for i: int in tries:
			count[_one(level, i, 0 if args.size() < 2 else args[1].to_int())] += 1
		print("%s, %d tries: %s" % [level, tries, count])
	quit()


func _one(level: String, number: int, start: int) -> String:
	var kit := Kit.new(["shihou", "itsuki"])
	var move: Dictionary = kit.rules.fighters[0].moves[MOUNTAIN]
	if start > 0:
		move.total = int(move.total) + start - int(move.start)
		move.start = start
	var other: Callable = kit.computer(level, 500 + number, 1)
	var state: Dictionary = Match.new_state(kit.rules)
	var reach: float = float(int(move.travel) + int(move.reach))
	var from: int = 90 + (number * 37) % 240
	var pressed: int = -1
	for tick: int in 1500:
		var me: Dictionary = state.fighters[0]
		var you: Dictionary = state.fighters[1]
		# Nothing is taken off either, so that every try reaches its press.
		me.health = 1000
		you.health = 1000
		var word: int = 0
		var apart: float = Vector2(me.x - you.x, me.z - you.z).length()
		if pressed < 0 and tick >= from and me.action in ["idle", "walk"]:
			me.energy = Energy.full(kit.rules.combat)
			if apart < reach - 1500.0 and you.action in ["idle", "walk"]:
				word = InputWord.ULTIMATE
				pressed = tick
			else:
				# Walk toward it, by where it is on screen.
				var side: float = Vector2(you.x - me.x, you.z - me.z).dot(
						Vector2.from_angle(TAU * int(state.view) / 65536.0))
				word = InputWord.RIGHT if side > 0.0 else InputWord.LEFT
		for event: Dictionary in Match.advance(state, kit.rules, [word, other.call(state)]):
			if pressed >= 0 and event.kind == "block" and int(event.who) == 0:
				return "blocked"
		if pressed >= 0:
			if int(state.scene_left) > 0:
				return "struck"
			if tick > pressed + 2 and state.fighters[0].attack != MOUNTAIN:
				return "stopped first" if state.fighters[0].action != "idle" else "missed"
	return "missed"
