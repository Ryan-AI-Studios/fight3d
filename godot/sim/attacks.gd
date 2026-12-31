# Which attack a press starts, and how an attack runs and follows into another.
# A fighter keeps only the move's name and counters; the move itself is in rules.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const Intent := preload("res://sim/intent.gd")
const InputWord := preload("res://sim/input_word.gd")
const Perch := preload("res://sim/perch.gd")
const FalseStep := preload("res://sim/false_step.gd")
const EchoCast := preload("res://sim/echo_cast.gd")
const Close := preload("res://sim/close.gd")

const ACTION: String = "attack"
## Buffer positions in the order of priority: Energy, Vertical, Horizontal, Kick.
const PRIORITY: Array[int] = [3, 1, 0, 2]
const LETTERS: Array[String] = ["H", "V", "K", "E"]
const ULTIMATE_BUTTON: int = 5
const ENERGY_BUTTON: int = 3
const VERTICAL_BUTTON: int = 1
const KICK_BUTTON: int = 2


static func move_of(fighter: Dictionary, rules: Dictionary) -> Dictionary:
	var move: Dictionary = rules.fighters[fighter.who].moves[fighter.attack]
	return move.long if int(fighter.long) != 0 else move


## Ends any attack, whether it ran out or was interrupted.
static func clear(fighter: Dictionary) -> void:
	fighter.attack = ""
	fighter.attack_tick = 0
	fighter.hit = 0
	fighter.queued = ""
	fighter.long = 0
	fighter.rhythm = 0
	fighter.opened = 0


## Starts the attack a buffered button asks for. Returns true if one began.
## air is true during a jump, which has one attack per button and one per jump.
## near says Close.near() held before either fighter did anything this tick.
static func try_start(fighter: Dictionary, opponent: Dictionary, rules: Dictionary,
		air: bool, near: bool = false) -> bool:
	var buffers: Array = fighter.buffers
	for button: int in PRIORITY:
		# Offered the Final Stroke, the match is over: nothing is paid for a move
		# that would pass through the loser.
		if int(buffers[button]) <= 0 or button == ENERGY_BUTTON and int(fighter.offered) != 0:
			continue
		var book: Dictionary = rules.fighters[fighter.who].by_input
		var direction: String = "air" if air else _direction(fighter, button)
		var plain: String = LETTERS[button]
		var key: String = direction + " " + plain if direction != "" else plain
		if not air and Perch.of(fighter, rules).get("input", "") == key:
			consume(buffers, button)
			clear(fighter)
			Perch.begin(fighter, opponent)
			return true
		if not air and FalseStep.of(fighter, rules).get("input", "") == key:
			consume(buffers, button)
			clear(fighter)
			FalseStep.begin(fighter, opponent, rules)
			return true
		if not air and EchoCast.of(fighter, rules).get("input", "") == key:
			# One copy at a time: this press is spent, and one made with it still counts.
			if int(fighter.echo) != 0:
				buffers[button] = 0
				continue
			consume(buffers, button)
			# Short of Energy, as for any Energy move: nothing else takes its place.
			if not EchoCast.pays(fighter, rules):
				fighter.denied = 1
				return false
			clear(fighter)
			EchoCast.begin(fighter, opponent, rules)
			return true
		# With no direction only: a press that aims somewhere stays the ordinary one.
		if near and not air and direction == "" and Close.named(rules, fighter.who, plain) != "":
			consume(buffers, button)
			return _pay(fighter, opponent, rules, Close.named(rules, fighter.who, plain), true)
		if not book.has(key):
			# A direction with no move of its own gives the plain attack.
			if air or not book.has(plain):
				continue
			key = plain
		consume(buffers, button)
		return _pay(fighter, opponent, rules, book[key], not air)
	return false


## The attack a button asks for on top of Perch. Returns true if one began.
static func try_perched(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> bool:
	var buffers: Array = fighter.buffers
	var book: Dictionary = rules.fighters[fighter.who].by_input
	for button: int in PRIORITY:
		var key: String = "perch " + LETTERS[button] if button < LETTERS.size() else ""
		if int(buffers[button]) > 0 and book.has(key):
			consume(buffers, button)
			return _pay(fighter, opponent, rules, book[key], true)
	return false


## A press for a move that is timed counts while time stands still only in the
## last ticks of it, once the blow has reached. left is how many follow this one.
static func eat_early(fighter: Dictionary, rules: Dictionary, left: int) -> void:
	if fighter.attack == "":
		return
	var move: Dictionary = move_of(fighter, rules)
	if move.rhythm != "" and (int(fighter.rhythm) == 0 or left >= int(move.rhythm_early)):
		fighter.buffers[VERTICAL_BUTTON] = 0


## Begins the Ultimate if it is remembered. It comes before every other button.
static func try_ultimate(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> bool:
	var book: Dictionary = rules.fighters[fighter.who].by_input
	if int(fighter.buffers[ULTIMATE_BUTTON]) <= 0 or not book.has("U") \
			or int(fighter.offered) != 0:
		return false
	var age: int = fighter.buffers[ULTIMATE_BUTTON]
	consume(fighter.buffers, ULTIMATE_BUTTON)
	var began: bool = _pay(fighter, opponent, rules, book["U"], true)
	# Refused, it still takes a Jump pressed with it or before, as it does buttons.
	if not began and int(fighter.jump_buffer) <= age:
		fighter.jump_buffer = 0
	return began


# The bar pays at the start of the move. A move it cannot afford only reports
# that, and no other move takes its place.
static func _pay(fighter: Dictionary, opponent: Dictionary, rules: Dictionary, name: String,
		grounded: bool) -> bool:
	var move: Dictionary = rules.fighters[fighter.who].moves[name]
	# One projectile of its own in the air at a time.
	if move.kind == "projectile" and int(fighter.shot) != 0:
		return false
	if int(move.cost) > int(fighter.energy):
		fighter.denied = 1
		return false
	fighter.energy = int(fighter.energy) - int(move.cost)
	begin(fighter, opponent, name, grounded)
	return true


## Begins a move on tick 1 facing the opponent. Grounded moves take the action.
static func begin(fighter: Dictionary, opponent: Dictionary, name: String, grounded: bool) -> void:
	clear(fighter)
	# The first attack after a Deflect worked is its direct follow-up.
	fighter.riposte = 2 if int(fighter.riposte) == 1 else 0
	fighter.attack = name
	fighter.attack_tick = 1
	if grounded:
		fighter.action = ACTION
		fighter.action_tick = 1
	var dx: int = int(opponent.x) - int(fighter.x)
	var dz: int = int(opponent.z) - int(fighter.z)
	if dx != 0 or dz != 0:
		fighter.facing = Fx.angle_of(dx, dz)


## Moves a ground attack on by one tick, into its follow-up if one was pressed.
## Returns false once it is over, leaving the fighter free.
static func advance(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> bool:
	var move: Dictionary = move_of(fighter, rules)
	var next: int = int(fighter.attack_tick) + 1
	move = _grow(fighter, rules, move, next)
	var last_live: int = int(move.start) + int(move.live) - 1
	if _timed(fighter, opponent, rules, move) or _cancelled(fighter, opponent, rules, move):
		return true
	_queue(fighter, rules, move, next, last_live)
	if fighter.queued != "" and next > last_live:
		begin(fighter, opponent, fighter.queued, true)
		return true
	if next > int(move.total):
		clear(fighter)
		if int(fighter.perch) == 0:
			return false
		Perch.settle(fighter, rules)
		return true
	fighter.attack_tick = next
	fighter.action_tick = next
	# A move off the weapon is up there until it strikes.
	if next >= int(move.start) and int(move.keeps_perch) == 0:
		fighter.perch = 0
	return true


# The button still down on a set tick draws the move out.
static func _grow(fighter: Dictionary, rules: Dictionary, move: Dictionary,
		tick: int) -> Dictionary:
	if not move.has("long") or tick != int(rules.fighters[fighter.who].long_staff.at_tick) \
			or int(fighter.word) & InputWord.BUTTONS[int(move.button)] == 0:
		return move
	fighter.long = 1
	return move.long


# A second blow that must be pressed as the first one lands: in the last ticks
# of the freeze or the first after it. A press at any other time is taken and
# does nothing.
static func _timed(fighter: Dictionary, opponent: Dictionary, rules: Dictionary,
		move: Dictionary) -> bool:
	if move.rhythm == "":
		return false
	var pressed: int = fighter.buffers[VERTICAL_BUTTON]
	var open: bool = int(fighter.rhythm) > 0
	fighter.rhythm = maxi(int(fighter.rhythm) - 1, 0)
	fighter.buffers[VERTICAL_BUTTON] = 0
	if not open or pressed != int(rules.movement.button_buffer_ticks) + 1:
		return false
	begin(fighter, opponent, move.rhythm, true)
	return true


# A move that hit cleanly may be cut short to climb into Perch.
static func _cancelled(fighter: Dictionary, opponent: Dictionary, rules: Dictionary,
		move: Dictionary) -> bool:
	if move.cancel != "perch" or int(fighter.opened) == 0 \
			or int(fighter.buffers[KICK_BUTTON]) <= 0:
		return false
	var book: Dictionary = rules.fighters[fighter.who].by_input
	if Perch.of(fighter, rules).get("input", "") != _direction(fighter, KICK_BUTTON) + " K":
		return false
	consume(fighter.buffers, KICK_BUTTON)
	clear(fighter)
	Perch.begin(fighter, opponent)
	return true


# The next of a string may be pressed from tick 1 until a while after the last
# live tick. A press is kept even if it arrives long before it can be used.
static func _queue(fighter: Dictionary, rules: Dictionary, move: Dictionary, tick: int,
		last_live: int) -> void:
	if fighter.queued != "" or tick > last_live + int(rules.combat.follow_window):
		return
	var buffers: Array = fighter.buffers
	var moves: Dictionary = rules.fighters[fighter.who].moves
	for button: int in PRIORITY:
		if int(buffers[button]) <= 0 or button == ENERGY_BUTTON and int(fighter.offered) != 0:
			continue
		for name: String in move.follow:
			if int(moves[name].button) == button:
				consume(buffers, button)
				fighter.queued = name
				return


# Takes a press, and with it any pressed at the same time or earlier.
static func consume(buffers: Array, used: int) -> void:
	var age: int = buffers[used]
	for i: int in buffers.size():
		if int(buffers[i]) <= age:
			buffers[i] = 0


# "", "toward", "away", "up", "down", "run" or "down_toward": Down then Toward
# first, then a run by how the fighter moves now, and otherwise what went with
# the button when it was pressed.
static func _direction(fighter: Dictionary, button: int) -> String:
	if int(fighter.aimed[button]) & Intent.SEQUENCE != 0:
		return "down_toward"
	if fighter.action == "run":
		return "away" if int(fighter.move) & Intent.AWAY != 0 else "run"
	var held: int = fighter.aimed[button]
	# In a diagonal, up or down decides.
	if held & Intent.UP != 0:
		return "up"
	if held & Intent.DOWN != 0:
		return "down"
	if held & Intent.TOWARD != 0:
		return "toward"
	return "away" if held & Intent.AWAY != 0 else ""
