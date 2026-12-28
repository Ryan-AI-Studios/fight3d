# Every one of Shihou's moves played against a dummy, as moves_suite.gd does
# Itsuki's, and what is his alone: the input that does nothing yet.
extends "res://tests/moves_suite.gd"

const InputWord := preload("res://sim/input_word.gd")
const MoveLoader := preload("res://data/move_loader.gd")
const Attacks := preload("res://sim/attacks.gd")
const Computers := preload("res://tests/computer_kit.gd")
const Practice := preload("res://modes/practice_match.gd")
const Front := preload("res://modes/front.gd")

## The page's table: name, start, block, hit.
const OWN: Array = [
	["Lazy Swing", 16, -5, 5], ["Other Way", 15, -8, 4], ["Pole Drop", 19, -9, 5],
	["Double Drop", 16, -11, "knockdown"], ["Scratch", 12, -2, 7], ["Scratch Scratch", 11, -6, 5],
	["Millwheel", 20, -8, 4], ["Stone Poke", 17, -10, 3], ["Shoulder Roll", 22, -7, "knockdown"],
	["Tail Feint", 27, -4, 10], ["Skyhook", 23, -18, "launch"], ["Grass Sweep", 22, -15, 0],
	["Toe Crusher", 20, -13, 2], ["Low Swipe", 14, -8, 2], ["Monkey Leap", 23, -6, 5],
	["Mountain Fall", 30, -9, "knockdown"], ["Two-Foot Stamp", 21, -5, 7],
	["Tumbling Swing", 20, -9, "knockdown"], ["Vaulting Kick", 22, -10, "knockdown"],
	["Baseball Slide", 16, -17, "knockdown"],
]
const OWN_AIR: Array = [["Air Swing", 12, 40], ["Air Smash", 15, 65], ["Air Kick", 9, 30]]
## Name, live, rest, height, reach in cm, damage.
const OWN_BODY: Dictionary = {
	"Lazy Swing": [3, 18, "high", 215, 45], "Other Way": [4, 21, "mid", 215, 50],
	"Pole Drop": [3, 23, "mid", 230, 75], "Double Drop": [3, 25, "mid", 230, 70],
	"Scratch": [2, 16, "high", 110, 30], "Scratch Scratch": [2, 19, "mid", 115, 30],
	"Millwheel": [6, 22, "mid", 210, 65], "Stone Poke": [3, 24, "mid", 280, 55],
	"Shoulder Roll": [6, 20, "mid", 150, 60], "Tail Feint": [4, 22, "mid", 220, 80],
	"Skyhook": [3, 31, "mid", 200, 65], "Grass Sweep": [4, 25, "low", 220, 45],
	"Toe Crusher": [3, 24, "low", 200, 50], "Low Swipe": [3, 18, "low", 110, 25],
	"Monkey Leap": [5, 19, "mid", 200, 60], "Mountain Fall": [4, 24, "mid", 215, 105],
	"Two-Foot Stamp": [5, 20, "mid", 120, 60], "Tumbling Swing": [6, 24, "mid", 230, 75],
	"Vaulting Kick": [6, 26, "mid", 240, 90], "Baseball Slide": [8, 27, "low", 185, 50],
}


func run(t: Check) -> void:
	var names: Array[String] = ["shihou", "shihou"]
	s = Strike.new(names)
	page = OWN
	air = OWN_AIR
	body = OWN_BODY
	super(t)
	_not_yet(t)
	_not_held_up(t)
	_no_energy(t)
	_says_so(t)
	_names(t)
	_lessons(t)


# Away and Kick is Perch, which is not in the game: it must not become a Scratch.
func _not_yet(t: Check) -> void:
	var k: Kit = s.k
	for case: Array in [[Kit.L | InputWord.KICK, "", "away K does nothing yet"],
			[InputWord.KICK, "Scratch", "a plain K still scratches"]]:
		k.reset()
		k.hold(int(case[0]))
		k.hold(0)
		t.equal(k.fighter(0).attack, case[1], case[2])


# A press that does nothing does not hold up another remembered with it.
func _not_held_up(t: Check) -> void:
	var k: Kit = s.k
	k.reset()
	var own: Dictionary = k.rules.fighters[0]
	var lacked: Array = own.not_yet
	own.not_yet = ["E"]
	# Energy comes first in the order and was pressed last.
	k.fighter(0).buffers[Attacks.PRIORITY[0]] = 2
	k.fighter(0).buffers[InputWord.BUTTONS.find(InputWord.HORIZONTAL)] = 5
	Attacks.try_start(k.fighter(0), k.fighter(1), k.rules, false)
	t.equal(k.fighter(0).attack, "Lazy Swing", "the other press is taken at once")
	own.not_yet = lacked


# He has no Energy moves yet: with a full bar, Energy and the Ultimate do
# nothing, and the computer never presses either.
func _no_energy(t: Check) -> void:
	var k: Kit = s.k
	var full: int = int(k.rules.combat.energy_segment) * int(k.rules.combat.energy_segments)
	for button: int in [InputWord.ENERGY, InputWord.ULTIMATE]:
		for direction: int in [0, Kit.L, Kit.R]:
			k.reset()
			k.fighter(0).energy = full
			k.hold(direction | button)
			k.hold(0, 0, 3)
			t.equal([k.fighter(0).attack, k.fighter(0).energy, k.fighter(0).denied],
					["", full, 0], "nothing for button %d" % button)
	var names: Array[String] = ["shihou", "itsuki"]
	var match_kit := Computers.new(names)
	var log: Array = []
	match_kit.play(match_kit.computer("hard", 3, 0), match_kit.computer("hard", 4, 1), log)
	t.ok(not log.is_empty() and log.all(func(words: Array) -> bool:
		return int(words[0]) & (InputWord.ENERGY | InputWord.ULTIMATE) == 0),
			"the computer never presses them for him")


func _says_so(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var practice := Practice.new()
	practice.fighters.assign(["shihou", "itsuki"])
	tree.root.add_child(practice)
	var side: int = practice.session.state.fighters[0].side
	var away: int = InputWord.LEFT if side > 0 else InputWord.RIGHT
	t.equal(practice.status_text(), "", "nothing to say at first")
	practice.step([away | InputWord.KICK, 0])
	t.equal(practice.status_text(), "Away and Kick does nothing yet",
			"Free Practice says why nothing happened")
	# In the air Away and Kick is the Air Kick, so there is nothing to explain.
	practice.reset_positions()
	practice.step([0, 0])
	practice._missing = 0.0
	for tick: int in 12:
		practice.step([InputWord.JUMP if tick == 0 else 0, 0])
	practice.step([away | InputWord.KICK, 0])
	t.equal([practice.session.state.fighters[0].attack, practice.status_text()], ["Air Kick", ""],
			"nothing said of an Air Kick")
	# In a string the press is the next of it, whatever is held.
	practice.reset_positions()
	for tick: int in 90:
		practice.step([0, 0])
	practice._missing = 0.0
	practice.step([InputWord.KICK, 0])
	practice.step([0, 0])
	practice.step([away | InputWord.KICK, 0])
	var said: String = practice.status_text()
	for tick: int in 30:
		if practice.session.state.fighters[0].attack != "Scratch Scratch":
			practice.step([0, 0])
	t.equal([practice.session.state.fighters[0].attack, said], ["Scratch Scratch", ""],
			"nothing said of the second Scratch")
	# What is pressed for a recording is not said once it is over.
	for tick: int in 90:
		practice.step([0, 0])
	practice.recorder.state = Practice.Recorder.RECORDING
	practice.step([away | InputWord.KICK, 0])
	t.equal(practice._missing, 0.0, "nothing kept while recording")
	practice.recorder.state = Practice.Recorder.PLAYING
	practice._kicking = false
	practice._notice_missing(0, Practice.Relative.AWAY | InputWord.KICK)
	t.equal(practice._missing, 0.0, "nothing kept while a recording plays")
	practice.recorder.state = Practice.Recorder.IDLE
	# The last tick of a full recording is recorded, though it has already stopped.
	practice._kicking = false
	practice._recorded = true
	practice._notice_missing(0, Practice.Relative.AWAY | InputWord.KICK)
	t.equal(practice._missing, 0.0, "nor on the last tick of a recording")
	tree.root.remove_child(practice)
	practice.queue_free()


# Lessons are Itsuki's alone so far: picking Shihou does not carry into them.
func _lessons(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var front := Front.new()
	front.save_folder = "user://tests/shihou_lessons"
	tree.root.add_child(front)
	front.fighters.chosen.assign(["shihou", "shihou"])
	front.choose("lessons")
	t.ok(front.menu._note.text.contains("Shihou has no Lessons yet"), "the list says so")
	front.start("lesson", "movement")
	t.equal(Array(front.running.fighters), ["itsuki", "itsuki"], "and they are played with Itsuki")
	front.back()
	tree.root.remove_child(front)
	front.queue_free()


# A slip in not_yet would let the plain attack back without a word.
func _names(t: Check) -> void:
	var text: String = FileAccess.get_file_as_string("res://data/moves/shihou.json")
	var combat: Dictionary = s.k.rules.combat
	t.equal(MoveLoader.read_text(text, "shihou", combat).error, "", "the file is taken")
	for wrong: String in ['"back K"', '"away k"', '""', '"away K", "away K"']:
		var changed: String = text.replace('"away K"', wrong)
		t.ok(changed != text and MoveLoader.read_text(changed, "shihou", combat).error != "",
				"not_yet %s is refused" % wrong)
