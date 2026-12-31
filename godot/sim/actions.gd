# Chooses what a fighter is doing on this tick.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const InputWord := preload("res://sim/input_word.gd")
const History := preload("res://sim/history.gd")
const Intent := preload("res://sim/intent.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Dash := preload("res://sim/dash.gd")
const Throws := preload("res://sim/throws.gd")
const Deflect := preload("res://sim/deflect.gd")
const Perch := preload("res://sim/perch.gd")
const FalseStep := preload("res://sim/false_step.gd")
const EchoCast := preload("res://sim/echo_cast.gd")

const IDLE: String = "idle"
const STEP: String = "step"
const DASH: String = "dash"
const RUN: String = "run"
const GUARD: String = "guard"
const DUCK: String = "duck"
const TAKEOFF: String = "takeoff"
const AIR: String = "air"
const LAND: String = "land"


## Free fighters may start something new and turn to face the opponent.
static func is_free(action: String) -> bool:
	return action in [IDLE, STEP, DASH, RUN, GUARD, DUCK]


## Remembers buttons, Jump among them, until they can be used.
## A button keeps the direction that went with it when it was pressed, since a
## wait or a freeze must not change which attack was asked for.
static func buffer(fighter: Dictionary, rules: Dictionary, read: Dictionary, tick: int) -> void:
	var buffers: Array = fighter.buffers
	for i: int in InputWord.BUTTONS.size():
		if int(read.buttons) & InputWord.BUTTONS[i] != 0:
			buffers[i] = int(rules.movement.button_buffer_ticks) + 1
			fighter.aimed[i] = History.recent_direction(fighter, rules, tick) \
					| _sequence_bit(fighter, rules, i, tick)
	if int(read.buttons) & InputWord.THROW != 0:
		fighter.throw_press = int(rules.movement.button_buffer_ticks) + 1
	if int(fighter.offered) != 0 and History.final_input(fighter, rules, tick,
			int(buffers[Attacks.ENERGY_BUTTON]) > 0):
		fighter.asked = 1
		buffers[Attacks.ENERGY_BUTTON] = 0
	# Noted after it is asked about: Down has to come before the rest.
	if int(fighter.held) & Intent.DOWN != 0:
		fighter.down_at = tick
	if History.deflect_input(fighter, rules, tick):
		fighter.deflect_wait = int(rules.movement.button_buffer_ticks) + 1
	if int(read.buttons) & InputWord.JUMP != 0:
		# On the way down it is kept longer, to spring up as he lands.
		var kept: int = rules.movement.button_buffer_ticks
		if fighter.action in [Reactions.FALL, Reactions.LAUNCHED]:
			# And one more: it is used the tick after he lands.
			kept = int(rules.combat.spring_press_ticks) + 1
		fighter.jump_buffer = kept + 1


## Counts the buffers down at the end of a tick. While a dash is committed an
## attack or a Jump keeps its memory, so that no press made then is lost.
static func age_buffers(fighter: Dictionary, rules: Dictionary) -> void:
	if not _committed(fighter, rules.movement):
		var buffers: Array = fighter.buffers
		for i: int in buffers.size():
			buffers[i] = maxi(int(buffers[i]) - 1, 0)
		fighter.jump_buffer = maxi(int(fighter.jump_buffer) - 1, 0)
	fighter.dash_wait = maxi(int(fighter.dash_wait) - 1, 0)
	for key: String in ["throw_press", "deflect_wait", "throw_safe"]:
		fighter[key] = maxi(int(fighter[key]) - 1, 0)


## Sets action, action_tick and any attack. Returns the name of a movement
## action that began, "land" for a landing, or "".
static func choose(fighter: Dictionary, opponent: Dictionary, rules: Dictionary,
		read: Dictionary) -> String:
	var action: String = fighter.action
	var tick: int = fighter.action_tick
	var movement: Dictionary = rules.fighters[int(fighter.who)].movement
	if int(fighter.perch) > 0:
		fighter.perch = int(fighter.perch) + 1
	if Perch.is_settled(fighter, rules) and Attacks.try_perched(fighter, opponent, rules):
		return ""
	match action:
		TAKEOFF:
			var left: String = _sequence(fighter, tick, movement.takeoff_ticks, AIR)
			# A press remembered from takeoff is used on the first tick in the air.
			if left == AIR:
				Attacks.try_start(fighter, opponent, rules, true)
			return left
		AIR:
			return _air(fighter, opponent, rules)
		LAND:
			if tick < int(fighter.stun):
				fighter.action_tick = tick + 1
				return ""
		Attacks.ACTION:
			if Attacks.advance(fighter, opponent, rules):
				return ""
		Deflect.ACTION:
			if Deflect.advance(fighter, rules.combat):
				return ""
		Perch.ACTION, Perch.HOP:
			if Perch.advance(fighter, rules):
				return ""
		FalseStep.ACTION:
			if FalseStep.advance(fighter, opponent, rules):
				return ""
		EchoCast.ACTION:
			if EchoCast.advance(fighter, rules):
				return ""
		Throws.REACH, Throws.HOLD, Throws.HELD, Throws.TOSS, Throws.BROKE:
			if Throws.advance(fighter, rules.combat):
				return ""
	if Reactions.is_reaction(action):
		var next: String = Reactions.advance(fighter, rules)
		if next == "":
			Deflect.try_answer(fighter, rules.combat)
			return ""
		if next != "free":
			var began: String = _begin(fighter, next)
			# A launched fighter lands here; the other steps are silent.
			return LAND if action == Reactions.LAUNCHED else ("" if began == next else began)
	return _free(fighter, opponent, rules, read)


# Marks a press that Down then Toward came before, for one with a move for it.
static func _sequence_bit(fighter: Dictionary, rules: Dictionary, button: int, tick: int) -> int:
	if button >= Attacks.LETTERS.size() or not History.down_toward(fighter, rules, tick):
		return 0
	var key: String = "down_toward " + Attacks.LETTERS[button]
	var own: Dictionary = rules.fighters[fighter.who]
	var has: bool = own.by_input.has(key) or own.get("false_step", {}).get("input", "") == key
	return Intent.SEQUENCE if has else 0


static func _sequence(fighter: Dictionary, tick: int, length: int, next: String) -> String:
	if tick < length:
		fighter.action_tick = tick + 1
		return ""
	return _begin(fighter, next)


# A jump goes on, with at most one attack in it, until it lands.
static func _air(fighter: Dictionary, opponent: Dictionary, rules: Dictionary) -> String:
	var movement: Dictionary = rules.fighters[int(fighter.who)].movement
	if int(fighter.action_tick) >= int(movement.air_ticks):
		# Landing in the middle of the attack costs longer. A button pressed on
		# this tick stays remembered for the ground.
		var busy: bool = fighter.attack != "" \
				and int(fighter.attack_tick) < int(Attacks.move_of(fighter, rules).total)
		var ticks: int = rules.combat.air_attack_land_ticks if busy else movement.land_ticks
		Attacks.clear(fighter)
		fighter.stun = ticks
		return _begin(fighter, LAND)
	if fighter.attack == "":
		Attacks.try_start(fighter, opponent, rules, true)
	else:
		fighter.attack_tick = int(fighter.attack_tick) + 1
	fighter.action_tick = int(fighter.action_tick) + 1
	return ""


static func _free(fighter: Dictionary, opponent: Dictionary, rules: Dictionary,
		read: Dictionary) -> String:
	# Able to act, so whatever combo there was is over.
	fighter.combo_hits = 0
	fighter.combo_damage = 0
	fighter.combo_energy = 0
	var movement: Dictionary = rules.fighters[int(fighter.who)].movement
	var action: String = fighter.action
	var tick: int = fighter.action_tick
	var held: int = fighter.held
	var pressed: int = int(read.pressed) & Intent.DIRECTIONS
	if int(fighter.offered) != 0:
		# Able to move since the killing blow: the time of the offer runs from here.
		fighter.offered = 2
		# A request made comes before whatever else is being pressed. One made out of
		# reach comes to nothing.
		if int(fighter.asked) != 0:
			if _within(fighter, opponent, rules.combat.final_reach):
				return _keep(fighter, IDLE)
			fighter.asked = 0
	# Offered the Final Stroke and close enough, Down on its own moves nobody: it
	# begins the input, and a sidestep would carry the winner out of reach.
	if int(fighter.offered) != 0 and _within(fighter, opponent, rules.combat.final_reach):
		held &= ~Intent.DOWN
		pressed &= ~Intent.DOWN
	# A dash is a commitment: for its first ticks nothing else comes out of it.
	# A button pressed meanwhile comes out as soon as that is over.
	if _committed(fighter, movement) and tick + 1 < int(movement.dash_commit_ticks):
		Dash.remember(fighter, movement, pressed)
		fighter.action_tick = tick + 1
		return ""
	# The Ultimate comes before all, then Throw, then an attack; any of them wins
	# over a Jump pressed with it.
	if Attacks.try_ultimate(fighter, opponent, rules):
		fighter.jump_buffer = 0
		return ""
	if Throws.try_start(fighter, opponent):
		fighter.jump_buffer = 0
		return Throws.REACH
	if Attacks.try_start(fighter, opponent, rules, false, read.near):
		fighter.jump_buffer = 0
		return ""
	if int(fighter.jump_buffer) > 0:
		fighter.jump_buffer = 0
		return _begin(fighter, TAKEOFF)
	if int(fighter.deflect_wait) > 0:
		fighter.deflect_wait = 0
		fighter.facing = Fx.angle_of(int(opponent.x) - int(fighter.x), int(opponent.z) - int(fighter.z))
		return _begin(fighter, Deflect.ACTION)
	if int(fighter.word) & InputWord.GUARD != 0:
		return _keep(fighter, DUCK if held & Intent.DOWN != 0 else GUARD)
	if action == DASH:
		Dash.remember(fighter, movement, pressed)
		if int(fighter.dash_wait) > 0 and tick + 1 >= int(movement.dash_restart_tick):
			return _move_off(fighter, movement, fighter.dash_press)
		if tick < (movement.dash_weights as Array).size():
			fighter.action_tick = tick + 1
			return ""
	elif action == STEP:
		if pressed != 0 and tick + 1 >= int(movement.step_restart_tick):
			return _move_off(fighter, movement, held)
		# A diagonal pressed a moment apart still counts as one press.
		if pressed != 0 and tick < int(movement.step_redirect_ticks):
			if Dash.plain(held) and not Dash.plain(fighter.move):
				Dash.start(fighter, movement, tick * int(movement.dash_open_units[0]))
			fighter.move = held
		if Dash.plain(fighter.move):
			# Let go early, it was a dash. Held on, it goes on into circling.
			if held & int(fighter.move) == 0:
				if tick <= int(movement.dash_decide_ticks):
					fighter.action = DASH
					fighter.action_tick = tick + 1
					return DASH
			elif tick < (movement.dash_open_units as Array).size():
				fighter.action_tick = tick + 1
				return ""
		elif tick < int(movement.step_ticks):
			fighter.action_tick = tick + 1
			return ""
	elif action != RUN and pressed != 0:
		return _move_off(fighter, movement, held)
	# A direction held past a step, or through something else, is a run.
	if held == 0:
		return _keep(fighter, IDLE)
	fighter.move = held
	return _keep(fighter, RUN)


static func _within(fighter: Dictionary, opponent: Dictionary, reach: int) -> bool:
	var dx: int = int(opponent.x) - int(fighter.x)
	var dz: int = int(opponent.z) - int(fighter.z)
	return Fx.isqrt(dx * dx + dz * dz) <= reach


static func _committed(fighter: Dictionary, movement: Dictionary) -> bool:
	return fighter.action == DASH and int(fighter.action_tick) < int(movement.dash_commit_ticks)


static func _move_off(fighter: Dictionary, movement: Dictionary, move: int) -> String:
	fighter.move = move
	Dash.start(fighter, movement)
	return _begin(fighter, STEP)


static func _keep(fighter: Dictionary, action: String) -> String:
	if fighter.action != action:
		return _begin(fighter, action)
	fighter.action_tick = int(fighter.action_tick) + 1
	return ""


static func _begin(fighter: Dictionary, action: String) -> String:
	fighter.action = action
	fighter.action_tick = 1
	return "" if action == IDLE else action
