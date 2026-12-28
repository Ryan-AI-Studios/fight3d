# The choices on the controls screen, row by row, as the cursor walks them.
extends RefCounted

const Actions := preload("res://input/actions.gd")
const Presets := preload("res://input/presets.gd")


## An open dialog replaces the rows with its own options.
static func of(dialog: Dictionary, can_leave: bool = false) -> Array:
	if not dialog.is_empty():
		return [dialog["options"].map(func(option: Array) -> String: return option[0])]
	var result: Array = [["player:0", "player:1", "layout:pad", "layout:kb_solo", "layout:kb_shared"],
		Array(Presets.NAMES).map(func(name: String) -> String: return "preset:" + name)]
	for action: String in Actions.ALL:
		result.append(["change:" + action, "add:" + action, "clear:" + action])
	result.append(["join", "test", "reset", "done"])
	if can_leave:
		(result.back() as Array).append("menu")
	return result
