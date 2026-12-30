# The view's clock for tools that play a strike over and over to find its arms:
# it runs by the match's tick, holds nothing still and never forgets, as the view
# did when the committed rows were found. The game itself draws by still_clock.gd.
extends "res://view/still_clock.gd"


func see(_state: Dictionary) -> void:
	pass


func now(newer: Dictionary, into: float) -> float:
	return float(newer.tick) + into


func went_back(_newer: Dictionary) -> bool:
	return false


func reach(_newer: Dictionary, blend: float) -> float:
	return blend


func holds(_i: int, _moving: bool) -> bool:
	return false
