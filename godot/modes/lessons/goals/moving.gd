# Judging the goals that ask for movement: doing it, or not being there.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Actions := preload("res://sim/actions.gd")
const Attacks := preload("res://sim/attacks.gd")
const Stage := preload("res://modes/lessons/stage.gd")
const Perch := preload("res://sim/perch.gd")


static func act(t: RefCounted, state: Dictionary, goal: Dictionary) -> String:
	var me: Dictionary = state.fighters[0]
	var meets: bool = me.action == goal.action
	if meets and goal.has("way"):
		var move: int = me.move
		var side: bool = move & (4 | 8) != 0 and move & (1 | 2) == 0
		meets = side if goal.way == "side" else move == 1
	if meets and goal.has("held"):
		meets = t.word & Stage.word(goal.held) != 0
	# A single step is one that was let go: it must end standing, not running.
	if goal.action == Actions.STEP:
		if meets:
			t.counted = true
		elif t.counted:
			t.counted = false
			return "success" if me.action == Actions.IDLE else "late"
		return ""
	if not meets:
		t.held_ticks = 0
		t.counted = false
		return ""
	t.held_ticks += 1
	if t.held_ticks >= int(goal.get("ticks", 1)) and not t.counted:
		t.counted = true
		return "success"
	return ""


static func avoid(t: RefCounted, events: Array, state: Dictionary) -> String:
	var me: Dictionary = state.fighters[0]
	var them: Dictionary = state.fighters[1]
	for event: Dictionary in events:
		if event.who == 1 and event.kind in ["hit", "block"]:
			t.threat = ""
			return "wrong" if t.word & InputWord.GUARD != 0 else "late"
	if them.attack != "" and t.threat == "":
		var move: Dictionary = Attacks.move_of(them, t.rules)
		var apart := Vector2(int(them.x) - int(me.x), int(them.z) - int(me.z))
		if int(them.attack_tick) < int(move.start) \
				and apart.length() <= float(int(move.reach) + int(t.rules.movement.body_radius)):
			t.threat = them.attack
			t.moved_aside = false
	if t.threat == "":
		return ""
	# Out of its way: aside, or up where it passes underneath while it can reach.
	if String(t.step.goal.get("on", "")) == "perch":
		if them.attack != "" and Perch.is_up(me, t.rules):
			var cut: Dictionary = Attacks.move_of(them, t.rules)
			# While it can reach, and not in its recovery.
			var live: int = int(them.attack_tick) - int(cut.start)
			if live >= 0 and live < int(cut.live):
				t.moved_aside = true
	elif me.action in [Actions.DASH, Actions.STEP, Actions.RUN] and int(me.move) & (4 | 8) != 0:
		t.moved_aside = true
	if them.attack == "":
		t.threat = ""
		return "success" if t.moved_aside else ""
	return ""
