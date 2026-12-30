# "Load numbers again" in Free Practice: reads the data and the sword's turns
# from disk and starts the practice over with them.
extends RefCounted

const Loader := preload("res://data/loader.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const Units := preload("res://view/units.gd")


## Returns what to say under the menu, "" for nothing. practice is the match.
static func run(practice: Node) -> String:
	var loaded: Dictionary = Loader.load_rules(practice.fighters)
	if loaded.error != "":
		return "Not loaded: " + loaded.error
	var fresh: Dictionary = practice._match_rules(loaded.rules)
	# The session, the view and the hit shapes all hold this one dictionary.
	for held: Dictionary in [practice.session.rules, practice.view.rules()]:
		held.clear()
		held.merge(fresh)
	practice.hud.set_health([fresh.fighters[0].health, fresh.fighters[1].health])
	TurnPlan.read("res://view/model")
	practice.reset_positions()
	var stale := PackedStringArray()
	for fighter: Dictionary in fresh.fighters:
		for name: String in fighter.moves:
			# Only his arms have planned turns.
			if fighter.name == "Itsuki" and not stale.has(name) and TurnPlan.is_stale(name,
					fighter.moves[name], float(fighter.height) / Units.METER):
				stale.append(name)
	if stale.is_empty():
		return ""
	return "Reach changed for %s. Save through the table to get his arms right." % ", ".join(stale)
