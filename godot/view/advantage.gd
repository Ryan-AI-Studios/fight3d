# Who could act first after an exchange, and by how many ticks. It reads states
# for when, so it shows what the simulation did and not what the move data says.
extends RefCounted

const Actions := preload("res://sim/actions.gd")
const Attacks := preload("res://sim/attacks.gd")

var text: String = ""
var _waiting: bool = false
var _free: Array[int] = [-1, -1]
var _what: String = ""


## Call once for each tick with its confirmed events and the state after it.
func observe(events: Array, state: Dictionary, rules: Dictionary) -> void:
	var contacts: PackedStringArray = []
	for event: Dictionary in events:
		if event.kind == "hit" or event.kind == "block":
			contacts.append("%s %s" % [event.move, "blocked" if event.kind == "block" else "hit"])
	if not contacts.is_empty():
		_waiting = true
		_free = [-1, -1]
		_what = " and ".join(contacts)
		# No one is free on the tick of the contact itself.
		return
	if not _waiting:
		return
	for i: int in 2:
		if _free[i] < 0 and _could_act(state.fighters[i], rules):
			_free[i] = state.tick
	if _free[0] >= 0 and _free[1] >= 0:
		_waiting = false
		var ahead: int = _free[1] - _free[0]
		text = "%s: player 1 %s%d, player 2 %s%d" % [_what, "+" if ahead > 0 else "", ahead,
				"+" if ahead < 0 else "", -ahead]


# Free, or already doing what was asked for on the first free tick. A follow-up
# also begins on a first tick, but it cuts its parent short and is no free tick.
static func _could_act(fighter: Dictionary, rules: Dictionary) -> bool:
	if fighter.attack == "":
		if Actions.is_free(fighter.action):
			return true
		return fighter.action == Actions.TAKEOFF and int(fighter.action_tick) == 1
	return fighter.action == Attacks.ACTION and int(fighter.action_tick) == 1 \
			and int(rules.fighters[fighter.who].moves[fighter.attack].string) == 1
