# F3's effect quality and F4's reduced flash, kept in a small file so that
# whoever needs them chooses once. Without a folder nothing is read or written:
# only the game itself gets one, so every test and tool starts from the defaults.
# The simulation and replays know nothing of it.
extends RefCounted

const Look := preload("res://view/effects/look.gd")

const VERSION: int = 1
const MAX_BYTES: int = 4096

var reduced_flash: bool = false
var quality: int = Look.Quality.HIGH
## Where they are kept, or "" for nowhere.
var folder: String = ""


static func path(at: String) -> String:
	return at.path_join("picture.json")


## True if the screen is the one a player started: not one a script or a test
## put up, not without a picture, and not sent straight into a mode.
static func is_the_game(screen: Node, display: String, args: PackedStringArray) -> bool:
	return screen.get_tree().current_scene == screen and display != "headless" \
			and not Array(args).any(func(arg: String) -> bool: return arg.begins_with("--mode="))


## What the screen works with: what it was given, or the player's file in at
## when it is the game, or the defaults kept nowhere.
static func of(given: RefCounted, screen: Node, at: String) -> RefCounted:
	if given != null:
		return given
	var own: bool = is_the_game(screen, DisplayServer.get_name(), OS.get_cmdline_user_args())
	return read(at if own else "")


## The defaults for whatever is missing, broken or from a later version.
static func read(at: String) -> RefCounted:
	var result: RefCounted = (load("res://view/picture.gd") as GDScript).new()
	result.folder = at
	if at == "":
		return result
	var found: String = path(at)
	# A save cut off before the second file took the name still counts.
	if not FileAccess.file_exists(found):
		found += ".tmp"
	var data: Variant = _data(found)
	if data == null:
		return result
	if data.get("reduced_flash") is bool:
		result.reduced_flash = data.reduced_flash
	var level: Variant = data.get("quality")
	if level is float and level in [float(Look.Quality.LOW), float(Look.Quality.MEDIUM),
			float(Look.Quality.HIGH)]:
		result.quality = int(level)
	return result


## F4 and its state, for a match's line of keys.
static func flash_key(on: bool) -> String:
	return "F4: reduced flash (on)" if on else "F4: reduced flash (off)"


## Puts them on a match. Only what is not the default is set, so that a match
## with nothing kept stays exactly as it was built.
func apply(effects: Node) -> void:
	if quality != effects.effects.quality:
		effects.set_quality(quality)
	if reduced_flash:
		effects.effects.set_reduced_flash(true)


## Takes what the player has just chosen in a match with F3 or F4, and keeps
## it. Call after the match's effects, a child of it, have acted on the press.
func heard(event: InputEvent, effects: Node) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not key.physical_keycode in [KEY_F3, KEY_F4]:
		return
	reduced_flash = effects.effects.reduced_flash
	quality = effects.effects.quality
	if folder != "":
		save()


## Written beside the file and renamed, so that closing the game cannot cut it
## short. A file that cannot be used, a later version's among them, is kept aside.
func save() -> bool:
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	var at: String = path(folder)
	if FileAccess.file_exists(at) and _data(at) == null \
			and DirAccess.rename_absolute(at, at + ".old") != OK:
		return false
	var out: FileAccess = FileAccess.open(at + ".tmp", FileAccess.WRITE)
	if out == null or not out.store_string(JSON.stringify(
			{"version": VERSION, "reduced_flash": reduced_flash, "quality": quality})):
		return false
	out.close()
	return DirAccess.rename_absolute(at + ".tmp", at) == OK


# The contents of a file of this version, or null.
static func _data(at: String) -> Variant:
	var file: FileAccess = FileAccess.open(at, FileAccess.READ) if FileAccess.file_exists(at) \
			else null
	if file == null or file.get_length() > MAX_BYTES:
		return null
	var parser := JSON.new()
	if parser.parse(file.get_buffer(file.get_length()).get_string_from_ascii()) != OK \
			or not parser.data is Dictionary:
		return null
	var version: Variant = (parser.data as Dictionary).get("version")
	return parser.data if version is float and version == float(VERSION) else null
