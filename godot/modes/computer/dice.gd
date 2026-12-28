# A seeded generator of its own, so the same seed gives the same choices on
# every machine.
extends RefCounted

var _value: int = 0


func _init(seed_value: int) -> void:
	_value = (seed_value * 2654435761 + 12345) & 0x7FFFFFFF
	for i: int in 4:
		below(2)


## A number from 0 to count - 1. 0 when there is nothing to choose.
func below(count: int) -> int:
	_value = (_value * 1103515245 + 12345) & 0x7FFFFFFF
	return (_value >> 8) % maxi(count, 1)


func between(least: int, most: int) -> int:
	return least + below(most - least + 1)


func chance(percent: int) -> bool:
	return below(100) < percent


## An index picked in proportion to the weights, or -1 when all are zero.
func weighted(weights: Array) -> int:
	var total: int = 0
	for weight: int in weights:
		total += weight
	if total <= 0:
		return -1
	var at: int = below(total)
	for i: int in weights.size():
		at -= int(weights[i])
		if at < 0:
			return i
	return -1
