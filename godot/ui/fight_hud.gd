# Health bars, the clock, combo counts and the lines of text over a fight.
extends CanvasLayer

const Styles := preload("res://ui/styles.gd")
const Calls := preload("res://ui/match_calls.gd")

const WIDTH: float = 700.0
const EDGE: float = 60.0
## Ticks a finished combo stays on screen.
const LINGER: int = 90

var _fills: Array[ColorRect] = []
var _combos: Array[Label] = []
var _lingers: Array[int] = [0, 0]
var _clock: Label
var _help: Label
var _notice: Label
var _advantage: Label
var _max_health: int = 1000
var _titles: Array[Label] = []
var _names: Array = []
var _banner: Label
var _call: Label
var _calls := Calls.new()


func build(max_health: int, names: Array, colors: Array) -> void:
	_max_health = max_health
	for i: int in 2:
		var holder := Control.new()
		holder.set_anchors_preset(Control.PRESET_TOP_LEFT if i == 0 else Control.PRESET_TOP_RIGHT)
		add_child(holder)
		var left: float = EDGE if i == 0 else -EDGE - WIDTH
		_bar(holder, Vector2(left, 40.0), Vector2(WIDTH, 34.0), Color(0.16, 0.05, 0.05))
		_fills.append(_bar(holder, Vector2(left, 40.0), Vector2(WIDTH, 34.0), colors[i]))
		var title: Label = _text(holder, Vector2(left, 76.0), 28)
		_titles.append(title)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 \
				else HORIZONTAL_ALIGNMENT_RIGHT
		var combo: Label = _text(holder, Vector2(left, 140.0), 48)
		combo.horizontal_alignment = title.horizontal_alignment
		_combos.append(combo)
	_names = names
	_clock = _across(30.0, 48)
	_banner = _across(170.0, 56)
	_call = _across(295.0, 36)
	_notice = _across(120.0, 28)
	# Long notes break onto more lines instead of running off the screen.
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advantage = _across(970.0, 30)
	_help = _across(1020.0, 26)


func _bar(parent: Control, at: Vector2, size: Vector2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = at
	rect.size = size
	rect.color = color
	parent.add_child(rect)
	return rect


func _text(parent: Control, at: Vector2, size: int) -> Label:
	var label := Label.new()
	label.position = at
	label.size = Vector2(WIDTH, size * 1.4)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	parent.add_child(label)
	return label


func _across(top: float, size: int) -> Label:
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = top
	label.offset_bottom = top + size * 1.4
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	add_child(label)
	return label


func set_lines(help: String, notice: String, advantage: String) -> void:
	_help.text = help
	_notice.text = notice
	_advantage.text = advantage


## Once per tick, with its confirmed events.
func update(state: Dictionary, events: Array = []) -> void:
	_calls.observe(events, state)
	_call.text = _calls.text
	_call.add_theme_color_override("font_color", _calls.color)
	_banner.text = banner(state)
	for i: int in 2:
		_titles[i].text = "%s  (player %d)   rounds: %d" % [_names[i], i + 1, state.wins[i]]
	_clock.text = str(ceili(float(state.clock) / 60.0))
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		_fills[i].size.x = WIDTH * float(fighter.health) / float(_max_health)
		# Damage empties each bar from the screen edge inward, so what is left
		# sits beside the clock. Player 2's fill already starts there.
		if i == 0:
			_fills[i].position.x = EDGE + WIDTH - _fills[i].size.x
		# A combo is counted on the one hit and shown on the one hitting.
		var other: Dictionary = state.fighters[1 - i]
		if int(other.combo_hits) >= 2:
			_combos[i].text = "%d hits  %d" % [other.combo_hits, other.combo_damage]
			_lingers[i] = LINGER
		else:
			_lingers[i] = maxi(_lingers[i] - 1, 0)
			if _lingers[i] == 0:
				_combos[i].text = ""


## What the middle of the screen says between rounds of fighting.
static func banner(state: Dictionary) -> String:
	match String(state.phase):
		"opening":
			return "Round %d" % state.round
		"closing":
			if int(state.winner) == 2:
				return "Draw: both take the round"
			return "Player %d takes the round" % (int(state.winner) + 1)
		"over":
			var winner: int = 0 if int(state.wins[0]) > int(state.wins[1]) else 1
			return "Player %d wins the match\nJump to play again" % (winner + 1)
	return ""


func call_text() -> String:
	return _call.text


func banner_text() -> String:
	return _banner.text


func combo_text(player: int) -> String:
	return _combos[player].text


func health_width(player: int) -> float:
	return _fills[player].size.x


func health_left(player: int) -> float:
	return _fills[player].position.x
