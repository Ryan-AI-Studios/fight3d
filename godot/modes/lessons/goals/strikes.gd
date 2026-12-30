# Judging the goals that ask for an attack to land: one, or a combo.
extends RefCounted

const Attacks := preload("res://sim/attacks.gd")

## Ticks after the player's last attack in which its miss is told apart.
const SETTLE: int = 3


static func hit(t: RefCounted, events: Array, state: Dictionary, goal: Dictionary) -> String:
	if goal.get("echo", false):
		return _copy(t, events)
	for event: Dictionary in events:
		if event.kind == "hit" and event.who == 0:
			return "success" if event.move == goal.move else other(t, event.move, goal.move)
		if event.kind == "block" and event.who == 0:
			return "guarded" if event.move == goal.move else other(t, event.move, goal.move)
		if event.kind == "swing" and event.who == 0 and event.move != goal.move:
			return other(t, event.move, goal.move)
	return whiff(t, state)


# Only what the copy does counts: whatever it strikes with is what was struck.
static func _copy(t: RefCounted, events: Array) -> String:
	for event: Dictionary in events:
		if event.who != 0:
			continue
		if event.get("echo", false) and event.kind in ["hit", "block"]:
			t.counted = true
			return "success" if event.kind == "hit" else "guarded"
		# It goes after a strike that landed too, which has been told.
		if event.kind == "echo_gone":
			var told_already: bool = t.counted
			t.counted = false
			return "" if told_already else "late"
	return ""


## A goal the rules tell of by an event of their own: an Ultimate that landed,
## the Final Stroke begun.
static func told(t: RefCounted, events: Array, state: Dictionary, goal: Dictionary) -> String:
	for event: Dictionary in events:
		if event.who != 0:
			continue
		if event.kind == goal.kind:
			return "success"
		if event.kind == "final_fall":
			return "late"
		if goal.has("move") and event.kind == "block":
			return "guarded"
		if goal.has("move") and event.kind == "swing" and event.move != goal.move:
			return other(t, event.move, goal.move)
	return whiff(t, state) if goal.has("move") else ""


# Another attack than the one asked for came out: a running one says why.
static func other(t: RefCounted, move: String, wanted: String) -> String:
	var moves: Dictionary = t.rules.fighters[0].moves
	# A throw is no move of the list.
	t.came = move if moves.has(move) else "a throw"
	if not moves.has(move) or not String(moves[move].input).begins_with("run "):
		return "wrong"
	return "running_both" if moves.has(wanted) and String(moves[wanted].input).contains(" ") \
			else "running"


# An attack of the player's that has just run out without touching anything.
static func whiff(t: RefCounted, state: Dictionary) -> String:
	var me: Dictionary = state.fighters[0]
	if me.attack == "" or int(me.hit) != 0:
		return ""
	var move: Dictionary = Attacks.move_of(me, t.rules)
	# A shot lands long after its throw is over: being out of reach says nothing.
	if move.kind == "projectile" or int(me.attack_tick) != int(move.start) + int(move.live) - 1 + SETTLE:
		return ""
	var them: Dictionary = state.fighters[1]
	var apart := Vector2(int(them.x) - int(me.x), int(them.z) - int(me.z))
	return "far" if apart.length() > float(int(move.reach) + int(t.rules.movement.body_radius)) else "late"


static func combined(t: RefCounted, events: Array, state: Dictionary, goal: Dictionary) -> String:
	var result: String = ""
	var victim: Dictionary = state.fighters[1]
	for event: Dictionary in events:
		# The wrong opener is named as soon as it is swung, hit or not.
		# One swung just as a combo ran out is a late follow-up, told below.
		if event.kind == "swing" and event.who == 0 and int(victim.combo_hits) == 0 \
				and t.combo.is_empty() and event.move != goal.moves[0]:
			t.combo.clear()
			return other(t, event.move, goal.moves[0])
		if event.kind == "hit" and event.who == 0:
			if int(victim.combo_hits) <= 1:
				t.combo.clear()
				t.counted = false
			t.combo.append(event.move)
			var moves: Array = goal.moves
			var wanted: int = goal.get("hits", moves.size())
			# Once judged, right or wrong, nothing later in the same combo counts.
			if t.counted:
				continue
			if t.combo.size() <= moves.size() and t.combo[-1] != moves[t.combo.size() - 1]:
				t.counted = true
				result = other(t, event.move, moves[t.combo.size() - 1])
			elif t.combo.size() == wanted:
				t.counted = true
				result = "success"
		elif event.kind == "block" and event.who == 0 and not t.counted:
			# A run under way is judged once; a lone blow is told each time.
			t.counted = not t.combo.is_empty()
			var next: int = t.combo.size()
			result = other(t, event.move, goal.moves[next]) \
					if next < goal.moves.size() and event.move != goal.moves[next] else "guarded"
	if result != "":
		return result
	# The combo is over, short of what was asked: the next press came too late.
	if not t.combo.is_empty() and int(victim.combo_hits) == 0:
		t.combo.clear()
		var short: bool = not t.counted
		t.counted = false
		return "late" if short else ""
	return whiff(t, state) if t.combo.is_empty() else ""
