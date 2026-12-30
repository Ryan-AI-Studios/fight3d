# Health bars, the clock, combo counts and the lines of text over a fight.
extends CanvasLayer

const FinalScene := preload("res://view/final/final_scene.gd")
const UltimateScene := preload("res://view/energy/ultimate_scene.gd")
const Styles := preload("res://ui/styles.gd")
const Calls := preload("res://ui/match_calls.gd")
const Bars := preload("res://ui/energy_bars.gd")

const WIDTH: float = 700.0
const EDGE: float = 60.0
## Ticks a finished combo stays on screen.
const LINGER: int = 90

var _fills: Array[ColorRect] = []
var _energy: Array[Bars] = []
var _titles: Array[Label] = []
var _combos: Array[Label] = []
var _lingers: Array[int] = [0, 0]
var _clock: Label
var _help: Label
var _notice: Label
var _advantage: Label
var _max_health: Array = [1000, 1000]
## Each bar's title without the rounds won, and who the lines speak of.
var _bases: Array[String] = ["", ""]
var _speakers: Array = ["Player 1", "Player 2"]
var _rounds_shown: bool = true
var _banner: Label
var _call: Label
var _calls := Calls.new()
## The round being closed took the match and offered the Final Stroke.
var _last_round: bool = false


## What a full bar holds for each, when the numbers are loaded again.
func set_health(max_health: Array) -> void:
	_max_health = max_health


func build(max_health: Array, names: Array, colors: Array) -> void:
	_max_health = max_health
	for i: int in 2:
		var holder := Control.new()
		holder.set_anchors_preset(Control.PRESET_TOP_LEFT if i == 0 else Control.PRESET_TOP_RIGHT)
		add_child(holder)
		var left: float = EDGE if i == 0 else -EDGE - WIDTH
		_bar(holder, Vector2(left, 40.0), Vector2(WIDTH, 34.0), Color(0.16, 0.05, 0.05))
		_fills.append(_bar(holder, Vector2(left, 40.0), Vector2(WIDTH, 34.0), colors[i]))
		var bar := Bars.new()
		bar.build(Vector2(left, 80.0), WIDTH, colors[i], i == 1)
		holder.add_child(bar)
		_energy.append(bar)
		var title: Label = _text(holder, Vector2(left, 94.0), 28)
		_titles.append(title)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 \
				else HORIZONTAL_ALIGNMENT_RIGHT
		var combo: Label = _text(holder, Vector2(left, 140.0), 48)
		combo.horizontal_alignment = title.horizontal_alignment
		_combos.append(combo)
	for i: int in 2:
		set_title(i, "%s  (player %d)" % [names[i], i + 1])
	_clock = _across(30.0, 48)
	# All text in the middle stays above the fighters' heads or below their feet,
	# and clear of practice's own.
	_banner = _across(165.0, 52)
	_call = _across(104.0, 34)
	_notice = _across(885.0, 28)
	# Long notes break onto more lines instead of running off the screen.
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advantage = _across(970.0, 30)
	# Tall enough for three lines of move names, which build up from the bottom.
	_advantage.offset_top = 922.0
	_advantage.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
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


func set_title(player: int, text: String) -> void:
	_bases[player] = text
	_titles[player].text = text


## "You" for the one playing, so that the lines read as they should.
func set_speakers(names: Array) -> void:
	_speakers = names
	_calls.speakers = names


func show_rounds(shown: bool) -> void:
	_rounds_shown = shown


func show_clock(shown: bool) -> void:
	_clock.visible = shown


## Takes the combo counts away, for a new start.
func clear() -> void:
	_lingers = [0, 0]
	for combo: Label in _combos:
		combo.text = ""


func set_lines(help: String, notice: String, advantage: String) -> void:
	_help.text = help
	_notice.text = notice
	var size: int = 20 if "\n" in advantage else 30
	if _advantage.get_theme_font_size("font_size") != size:
		_advantage.add_theme_font_size_override("font_size", size)
	_advantage.text = advantage
	# A notice of several lines would run into the lines below it, so it stands
	# higher then, above the line a setting has too.
	var crowded: bool = advantage != "" and _notice.get_line_count() > 1
	_notice.offset_top = 700.0 if crowded else 885.0
	_notice.offset_bottom = 830.0 if crowded else 924.2
	_notice.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if crowded else VERTICAL_ALIGNMENT_TOP


## Once per tick, with its confirmed events.
func update(state: Dictionary, events: Array = []) -> void:
	# The lines at the bottom are not read during an Ultimate's scene.
	for line: Label in [_help, _notice, _advantage]:
		line.visible = UltimateScene.striker(state) < 0
	# The Final Stroke's scene is the whole picture: nothing lies over it.
	visible = not FinalScene.playing(state)
	_calls.observe(events, state)
	_call.text = _calls.text
	_call.add_theme_color_override("font_color", _calls.color)
	for event: Dictionary in events:
		_last_round = _last_round or event.kind == "final_offer"
	_last_round = _last_round and state.phase != "opening"
	_banner.text = banner(state, _speakers)
	# No round follows, so the match is what was won.
	if _last_round and state.phase == "closing":
		_banner.text = Calls.say(_speakers, int(state.winner), "wins", "win") + " the match"
	for i: int in 2:
		_titles[i].text = _bases[i] \
				+ ("   rounds: %d" % state.wins[i] if _rounds_shown else "")
	_clock.text = str(ceili(float(state.clock) / 60.0))
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		_fills[i].size.x = WIDTH * float(fighter.health) / float(_max_health[i])
		for event: Dictionary in events:
			if event.kind == "no_energy" and event.who == i:
				_energy[i].refuse()
		_energy[i].show_energy(fighter.energy)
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
static func banner(state: Dictionary, names: Array = ["Player 1", "Player 2"]) -> String:
	match String(state.phase):
		"opening":
			return "Round %d" % state.round
		"closing":
			if int(state.winner) == 2:
				return "Draw: both take the round"
			return Calls.say(names, int(state.winner), "takes", "take") + " the round"
		"over":
			# The rounds never end a match level; say so rather than pick one.
			if int(state.wins[0]) == int(state.wins[1]):
				return "Draw\nJump to play again"
			var winner: int = 0 if int(state.wins[0]) > int(state.wins[1]) else 1
			return Calls.say(names, winner, "wins", "win") + " the match\nJump to play again"
	return ""


func call_text() -> String:
	return _call.text


func banner_text() -> String:
	return _banner.text


func combo_text(player: int) -> String:
	return _combos[player].text


## How full each of a bar's three segments is drawn, 0 to 1, from the screen
## edge's side.
## For a mode in which Energy cannot be used, or one player whose fighter has no
## use for it.
func hide_energy(player: int = -1) -> void:
	for i: int in 2:
		if player in [-1, i]:
			_energy[i].visible = false


func set_energy_shown(player: int, on: bool) -> void:
	_energy[player].visible = on


func energy_bar_shown(player: int) -> bool:
	return _energy[player].visible


func energy_shown(player: int) -> Array:
	return _energy[player].shown()


func health_width(player: int) -> float:
	return _fills[player].size.x


func health_left(player: int) -> float:
	return _fills[player].position.x
