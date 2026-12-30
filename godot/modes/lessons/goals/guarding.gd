# Judging the goals of defense: block, punish, break a throw, Deflect.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Strikes := preload("res://modes/lessons/goals/strikes.gd")


static func block(t: RefCounted, events: Array, state: Dictionary, goal: Dictionary) -> String:
	for event: Dictionary in events:
		if event.who != 1:
			continue
		if event.kind == "block" and event.move == goal.move:
			return "success"
		if event.kind == "hit":
			if t.word & InputWord.GUARD != 0:
				return "height"
			return "early" if t.tick - int(t.pressed_at.get(InputWord.GUARD, -1000)) < 60 else "late"
	return ""


static func punish(t: RefCounted, events: Array, state: Dictionary) -> String:
	for event: Dictionary in events:
		if event.kind == "block" and event.who == 1:
			t.blocked_at = t.tick
		elif event.kind == "hit" and event.who == 1:
			t.blocked_at = -1000
			return "height" if t.word & InputWord.GUARD != 0 else "late"
		elif event.kind == "hit" and event.who == 0:
			var after: bool = t.tick - t.blocked_at <= 60
			t.blocked_at = -1000
			return "success" if after else "wrong"
		elif event.kind == "block" and event.who == 0:
			t.blocked_at = -1000
			return "late"
	return ""


static func escape(t: RefCounted, events: Array) -> String:
	for event: Dictionary in events:
		# Two throws that meet also break, with a strength of 1: not this.
		if event.kind == "escape" and event.who == 0 and int(event.strength) == 0:
			return "success"
		# A strike instead of the throw is named. A throw of the player's own, met
		# or not, was pressed before being grabbed.
		if event.who == 0 and event.kind in ["swing", "hit", "escape"]:
			if not (t.rules.fighters[0].moves as Dictionary).has(event.get("move", "")):
				return "early"
			if event.kind == "swing":
				return Strikes.other(t, event.move, "Throw")
		if event.kind == "hit" and event.who == 1:
			return "early" if t.tick - int(t.pressed_at.get(InputWord.THROW, -1000)) < 60 else "late"
	return ""


static func deflect(t: RefCounted, events: Array) -> String:
	for event: Dictionary in events:
		if event.kind == "deflected" and event.who == 0:
			return "success"
		if event.kind == "deflect_failed" and event.who == 0:
			return "early"
		if event.kind in ["hit", "block"] and event.who == 1:
			return "late"
	return ""
